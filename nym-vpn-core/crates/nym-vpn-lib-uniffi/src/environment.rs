// Copyright 2024 - Nym Technologies SA <contact@nymtech.net>
// SPDX-License-Identifier: GPL-3.0-only

use std::{path::PathBuf, sync::Arc};

use nym_vpn_lib_types::{
    FeatureFlags, Network, NetworkCompatibility, ParsedAccountLinks, SystemMessage, UserAgent,
};
use nym_vpn_network_config::NetworkCache;

use crate::error::VpnError;

#[derive(Clone, uniffi::Object)]
pub struct NymEnvironment {
    network: Box<nym_vpn_network_config::Network>,
}

impl NymEnvironment {
    pub fn inner(&self) -> &nym_vpn_network_config::Network {
        &self.network
    }

    pub fn export_to_env(&self) {
        // To bridge with old code, export to environment. New code should not rely on this.
        self.network.export_to_env();
    }

    async fn fetch_environment(
        cache_dir: PathBuf,
        network_name: String,
        user_agent: UserAgent,
    ) -> Result<Self, VpnError> {
        let mut network_cache =
            NetworkCache::new(cache_dir, &network_name, Some(user_agent.into()))
                .await
                .map_err(VpnError::internal)?;

        let network = if let Ok(network) = network_cache.network() {
            network
        } else {
            network_cache
                .fetch_if_stale()
                .await
                .map_err(|err| VpnError::FetchEnvironment {
                    details: err.to_string(),
                })?;
            network_cache.network().map_err(VpnError::internal)?
        };

        Ok(Self { network })
    }
}

#[uniffi::export(async_runtime = "tokio")]
impl NymEnvironment {
    /// Fetches the network environment details from the network name.
    ///
    /// On iOS, the heavy network-discovery fetch is driven on a dedicated
    /// `std::thread` with an explicitly larger (4 MiB) stack. The deep async
    /// state machine of `reqwest → hickory-proto → tokio-rustls → rustls →
    /// ring` overflows the ~512 KiB stack of an iOS Swift Concurrency
    /// cooperative thread when polled inline through `async_compat::Compat`
    /// (which is what `#[uniffi::export(async_runtime = "tokio")]` wraps the
    /// future in). The work is driven via `crate::TOKIO_RUNTIME.block_on(...)`
    /// so any runtime-bound singletons (reqwest client, hickory resolver) are
    /// owned by the same long-lived runtime that subsequently powers
    /// `NymVpnService` — keeping ownership consistent and avoiding the
    /// "singleton bound to dropped runtime" trap documented in
    /// `nym-vpn-api-client/src/fronted_http_client.rs`.
    ///
    /// Cancellation note: dropping the returned future on the Swift side
    /// cancels the `oneshot::Receiver` but does NOT cancel the in-flight
    /// fetch on the spawned thread. The fetch runs to completion (bounded by
    /// network timeouts) and its result is discarded.
    #[uniffi::constructor]
    pub async fn new_with_cache_dir(
        cache_dir: PathBuf,
        network_name: &str,
        user_agent: UserAgent,
    ) -> Result<Self, VpnError> {
        let network_name = network_name.to_owned();

        #[cfg(target_os = "ios")]
        {
            let (tx, rx) = tokio::sync::oneshot::channel();

            std::thread::Builder::new()
                .name("nym-env-init".into())
                .stack_size(4 * 1024 * 1024)
                .spawn(move || {
                    let result = crate::TOKIO_RUNTIME.block_on(Self::fetch_environment(
                        cache_dir,
                        network_name,
                        user_agent,
                    ));
                    let _ = tx.send(result);
                })
                .map_err(|err| {
                    VpnError::internal(format!("failed to spawn env init thread: {err}"))
                })?;

            rx.await.map_err(|_| {
                VpnError::internal("env init thread dropped before sending result")
            })?
        }

        #[cfg(not(target_os = "ios"))]
        {
            Self::fetch_environment(cache_dir, network_name, user_agent).await
        }
    }

    /// Sets up mainnet defaults without making any network calls. This means no system messages or
    /// account links will be available.
    #[uniffi::constructor]
    pub fn new_with_mainnet_fallback() -> Result<Self, VpnError> {
        nym_vpn_network_config::Network::mainnet_default()
            .map(|network| Self {
                network: Box::new(network),
            })
            .map_err(VpnError::internal)
    }

    pub fn network_name(&self) -> String {
        self.network.nym_network.network_name.clone()
    }

    /// Returns the currently set network environment
    pub fn current(&self) -> Network {
        Network::from(*self.network.clone())
    }

    pub fn system_messages(&self) -> Vec<SystemMessage> {
        self.network
            .nym_vpn_network
            .system_messages
            .current_iter()
            .cloned()
            .map(SystemMessage::from)
            .collect()
    }

    pub fn feature_flags(&self) -> Option<Arc<FeatureFlags>> {
        self.network
            .feature_flags
            .clone()
            .map(|feature_flags| Arc::new(FeatureFlags::from(feature_flags)))
    }

    pub fn network_compatibility(&self) -> Option<NetworkCompatibility> {
        self.network
            .system_configuration
            .as_ref()
            .and_then(|sc| sc.min_supported_app_versions.clone())
            .map(NetworkCompatibility::from)
    }

    pub fn account_links(
        &self,
        locale: &str,
        account_id: Option<String>,
    ) -> Result<ParsedAccountLinks, VpnError> {
        self.network
            .nym_vpn_network
            .clone()
            .try_into_parsed_links(locale, account_id.as_deref())
            .map_err(VpnError::internal)
            .map(ParsedAccountLinks::from)
    }
}
