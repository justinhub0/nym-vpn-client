import AppSettingsCore
import ConfigurationManagerClient
import ConnectionTypes
import Dependencies
import Foundation
import Logging
import Sharing
#if os(iOS)
import NymVPNLib
#endif

// MARK: - DependencyKey

extension GatewayManagerClient: DependencyKey {
    public static var liveValue: GatewayManagerClient {
        let manager = GatewayStateManager.shared
        return GatewayManagerClient(
            setup: { await MainActor.run { manager.setup() } },
            observe: { manager.makeStream() },
            localizedCountry: { code in
                MainActor.assumeIsolated { manager.localizedCountry(with: code) }
            },
            shouldDisplayRegion: { code in MainActor.assumeIsolated { manager.shouldDisplayRegion(with: code) } },
            moniker: { id in MainActor.assumeIsolated { manager.moniker(with: id) } },
            gatewayByIdAndType: { id, type in manager.gateway(with: id, gatewayType: type) },
            countryByCodeAndType: { code, type in manager.country(with: code, gatewayType: type) },
            countryByIdAndType: { id, type in manager.country(with: id, nodeType: type) },
            userFriendlyTitleForEntry: { entry in
                MainActor.assumeIsolated { manager.userFriendlyTitle(with: entry) }
            },
            countryCodeForEntry: { gateway in
                MainActor.assumeIsolated { manager.countryCode(with: gateway) }
            },
            containsQuic: { gateway in
                MainActor.assumeIsolated { manager.containsQuic(with: gateway) }
            },
            userFriendlyTitleForExit: { router in
                MainActor.assumeIsolated { manager.userFriendlyTitle(with: router) }
            },
            countryCodeForExit: { router in
                MainActor.assumeIsolated { manager.countryCode(with: router) }
            },
            containsStreaming: { router in
                MainActor.assumeIsolated { manager.containsStreaming(with: router) }
            }
        )
    }
}

// MARK: - GatewayStateManager

@MainActor private final class GatewayStateManager {
    static let shared = GatewayStateManager()

    nonisolated init() {}

    @Dependency(\.configurationManager)
    private var configurationManager
    #if os(macOS)
    @Dependency(\.grpcManager)
    private var grpcManager
    #endif

    @Shared(.gatewayStore)
    private var gatewayStoreRaw: String?

    private let logger = Logger(label: "GatewayStateManager")
    private let countriesSupportingRegions = ["US"]

    private var isLoading = false
    private var gatewayStore = GatewayNodeStore()
    private var entry: [GatewayNode] = []
    private var exit: [GatewayNode] = []
    private var vpn: [GatewayNode] = []
    private var entryCountries: [NymCountry] = []
    private var exitCountries: [NymCountry] = []
    private var vpnCountries: [NymCountry] = []

    private var subscribers: [UUID: AsyncStream<GatewayManagerClient.Event>.Continuation] = [:]
    private var autoUpdateTask: Task<Void, Never>?
    private var observationTask: Task<Void, Never>?
    #if os(macOS)
    private var grpcObservationTask: Task<Void, Never>?
    #endif

    #if os(iOS)
    private var gatewayWorker: GatewayWorkerActor?
    #endif

    func setup() {
        loadGatewayStore()
        loadPrebundledServersIfNecessary()
        updateGateways()
        startAutoUpdates()
        startObservingEnvironment()
    }

    nonisolated func makeStream() -> AsyncStream<GatewayManagerClient.Event> {
        AsyncStream { continuation in
            Task { @MainActor in
                let id = UUID()
                self.subscribers[id] = continuation
                continuation.onTermination = { [weak self] _ in
                    Task { @MainActor in self?.subscribers.removeValue(forKey: id) }
                }
            }
        }
    }

    private func broadcast(_ event: GatewayManagerClient.Event) {
        for continuation in subscribers.values {
            continuation.yield(event)
        }
    }

    // MARK: - Query methods

    func moniker(with gatewayId: String?) -> String? {
        entry.first(where: { $0.id == gatewayId })?.name
            ?? exit.first(where: { $0.id == gatewayId })?.name
            ?? vpn.first(where: { $0.id == gatewayId })?.name
    }

    func country(with code: String, gatewayType: NodeType) -> NymCountry? {
        let gateway: GatewayNode?
        switch gatewayType {
        case .entry:
            gateway = entry.first(where: { $0.location?.twoLetterIsoCountryCode == code })
        case .exit:
            gateway = exit.first(where: { $0.location?.twoLetterIsoCountryCode == code })
        case .vpn:
            gateway = vpn.first(where: { $0.location?.twoLetterIsoCountryCode == code })
        }
        if let gateway {
            return localizedCountry(with: gateway.location?.twoLetterIsoCountryCode)
        } else {
            return nil
        }
    }

    func country(with gatewayId: String?, nodeType: NodeType) -> NymCountry? {
        guard let gatewayId else { return nil }
        switch nodeType {
        case .entry:
            let code = entry.first { $0.id == gatewayId }?.location?.twoLetterIsoCountryCode
            return localizedCountry(with: code)
        case .exit:
            let code = exit.first { $0.id == gatewayId }?.location?.twoLetterIsoCountryCode
            return localizedCountry(with: code)
        case .vpn:
            let code = vpn.first { $0.id == gatewayId }?.location?.twoLetterIsoCountryCode
            return localizedCountry(with: code)
        }
    }

    func countryCode(with gateway: EntryGateway) -> String? {
        switch gateway {
        case let .country(code), let .lowLatencyCountry(code):
            return code
        case let .region(countryCode: code, region: _):
            return localizedCountry(with: code)?.code
        case let .gateway(identifier):
            return country(with: identifier, nodeType: .entry)?.code
                ?? country(with: identifier, nodeType: .vpn)?.code
        case .random:
            return nil
        }
    }

    func countryCode(with router: ExitRouter) -> String? {
        switch router {
        case .address:
            return nil
        case let .country(code):
            return code
        case let .gateway(identifier):
            return country(with: identifier, nodeType: .exit)?.code
                ?? country(with: identifier, nodeType: .vpn)?.code
        case let .region(countryCode: code, region: _):
            return localizedCountry(with: code)?.code
        case .random:
            return nil
        }
    }

    func userFriendlyTitle(with gateway: EntryGateway) -> String? {
        switch gateway {
        case let .country(code), let .lowLatencyCountry(code):
            return localizedCountry(with: code)?.name
        case let .region(countryCode: code, region: region):
            if let country = localizedCountry(with: code) {
                return "\(country.name), \(region)"
            } else {
                return region
            }
        case let .gateway(identifier):
            return moniker(with: identifier) ?? identifier
        case .random:
            return nil
        }
    }

    func userFriendlyTitle(with router: ExitRouter) -> String? {
        switch router {
        case .address:
            return nil
        case let .country(code):
            return localizedCountry(with: code)?.name
        case let .gateway(identifier):
            return moniker(with: identifier) ?? identifier
        case let .region(countryCode: code, region: region):
            if let country = localizedCountry(with: code) {
                return "\(country.name), \(region)"
            } else {
                return region
            }
        case .random:
            return nil
        }
    }

    func containsQuic(with gateway: EntryGateway) -> Bool {
        switch gateway {
        case let .country(countryCode), let .lowLatencyCountry(countryCode):
            return vpn.contains { $0.location?.twoLetterIsoCountryCode == countryCode && $0.isQuicAvailable }
        case let .region(countryCode, region):
            return vpn.contains { $0.location?.twoLetterIsoCountryCode == countryCode && $0.location?.region == region }
        case let .gateway(identifier):
            return vpn.contains { $0.id == identifier && $0.isQuicAvailable }
        case .random:
            return false
        }
    }

    func containsStreaming(with gateway: ExitRouter) -> Bool {
        switch gateway {
        case .address, .country, .region, .random:
            return false
        case let .gateway(identifier):
            return vpn.contains { $0.id == identifier && $0.isResidentialAvailable }
        }
    }

    func shouldDisplayRegion(with countryCode: String) -> Bool {
        countriesSupportingRegions.contains(countryCode)
    }

    func localizedCountry(with countryCode: String?) -> NymCountry? {
        guard let countryCode,
              !countryCode.isEmpty,
              let countryName = Locale.current.localizedString(forRegionCode: countryCode)
        else {
            return nil
        }
        return NymCountry(name: countryName, code: countryCode, regions: [])
    }

    func gateway(with gatewayId: String?, gatewayType: NodeType) -> GatewayNode? {
        switch gatewayType {
        case .entry:
            return entry.first(where: { $0.id == gatewayId })
        case .exit:
            return exit.first(where: { $0.id == gatewayId })
        case .vpn:
            return vpn.first(where: { $0.id == gatewayId })
        }
    }
}

// MARK: - Loading and Updating

private extension GatewayStateManager {
    func updateGateways() {
        guard !isLoading, needsReload() else {
            if entry.isEmpty || exit.isEmpty || vpn.isEmpty {
                loadGatewaysFromStore()
            }
            return
        }
        isLoading = true
        Task { [weak self] in
            await self?.fetchGateways()
        }
    }

    func fetchGateways() async {
        do {
            #if os(iOS)
            let worker = getOrCreateWorker()
            let result = try await worker.fetchGateways()
            #elseif os(macOS)
            let result = try await fetchGatewaysmacOS()
            #endif

            guard !result.entry.isEmpty, !result.exit.isEmpty, !result.vpn.isEmpty else {
                logger.info("Empty gateways from API")
                isLoading = false
                return
            }

            entry = result.entry
            exit = result.exit
            vpn = result.vpn

            broadcast(.entryGatewaysChanged(result.entry))
            broadcast(.exitGatewaysChanged(result.exit))
            broadcast(.vpnGatewaysChanged(result.vpn))

            gatewayStore.entry = result.entry
            gatewayStore.exit = result.exit
            gatewayStore.vpn = result.vpn
            gatewayStore.lastFetchDate = Date()

            storeGatewayStore()
            updateCountriesFromGateways()
            isLoading = false
        } catch {
            logger.error("Failed to fetch gateways: \(error.localizedDescription)")
            isLoading = false
        }
    }

    #if os(macOS)
    func fetchGatewaysmacOS() async throws -> (entry: [GatewayNode], exit: [GatewayNode], vpn: [GatewayNode]) {
        let entry = try await grpcManager.gateways(.entry)
        let exit = try await grpcManager.gateways(.exit)
        let vpn = try await grpcManager.gateways(.vpn)
        return (entry, exit, vpn)
    }
    #endif

    #if os(iOS)
    func getOrCreateWorker() -> GatewayWorkerActor {
        if let existing = gatewayWorker {
            return existing
        }
        let worker = GatewayWorkerActor(configurationManager: configurationManager)
        gatewayWorker = worker
        return worker
    }
    #endif

    func updateCountriesFromGateways() {
        Task { [weak self] in
            guard let self else { return }
            let entryRaw = countriesFromNodes(entry)
            let exitRaw = countriesFromNodes(exit)
            let vpnRaw = countriesFromNodes(vpn)

            let localizedEntry = localizeAndSortCountries(entryRaw)
            let localizedExit = localizeAndSortCountries(exitRaw)
            let localizedVpn = localizeAndSortCountries(vpnRaw)

            await MainActor.run { [weak self] in
                guard let self else { return }
                entryCountries = localizedEntry
                exitCountries = localizedExit
                vpnCountries = localizedVpn
                broadcast(.entryCountriesChanged(localizedEntry))
                broadcast(.exitCountriesChanged(localizedExit))
                broadcast(.vpnCountriesChanged(localizedVpn))
            }
        }
    }

    func startAutoUpdates() {
        autoUpdateTask?.cancel()
        autoUpdateTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(300))
                guard !Task.isCancelled else { break }
                await MainActor.run { self?.updateGateways() }
            }
        }
    }

    func startObservingEnvironment() {
        observationTask?.cancel()
        observationTask = Task { [weak self] in
            guard let self else { return }
            for await event in configurationManager.observe() {
                if case .currentEnvChanged = event {
                    await MainActor.run { [weak self] in
                        guard let self else { return }
                        gatewayStore.lastFetchDate = nil
                        #if os(iOS)
                        gatewayWorker = nil
                        #endif
                        Task { await self.fetchGateways() }
                    }
                }
            }
        }
        #if os(macOS)
        grpcObservationTask?.cancel()
        grpcObservationTask = Task { [weak self] in
            guard let self else { return }
            for await event in grpcManager.observe() {
                if case .isServingChanged(let serving) = event, serving {
                    await MainActor.run { self.updateGateways() }
                }
            }
        }
        #endif
    }

    func needsReload() -> Bool {
        guard let lastFetchDate = gatewayStore.lastFetchDate else { return true }
        return Date().timeIntervalSince(lastFetchDate) > 600
    }

    func loadGatewaysFromStore() {
        entry = gatewayStore.entry
        exit = gatewayStore.exit
        vpn = gatewayStore.vpn
    }

    func storeGatewayStore() {
        $gatewayStoreRaw.withLock { $0 = gatewayStore.rawValue }
    }

    func localizeAndSortCountries(_ countries: [NymCountry]) -> [NymCountry] {
        var localized = countries.compactMap { country -> NymCountry? in
            guard var localizedCountry = localizedCountry(with: country.code) else { return nil }
            localizedCountry.regions = country.regions
            return localizedCountry
        }
        localized.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        return localized
    }

    func countriesFromNodes(_ nodes: [GatewayNode]) -> [NymCountry] {
        var citiesByRegionByCountry: [String: [String: Set<String>]] = [:]
        nodes.compactMap(\.location).forEach { location in
            let code = location.twoLetterIsoCountryCode.uppercased()
            let region = location.region.trimmingCharacters(in: .whitespacesAndNewlines)
            let city = location.city.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !region.isEmpty, !city.isEmpty else { return }
            citiesByRegionByCountry[code, default: [:]][region, default: []].insert(city)
        }

        var result: [NymCountry] = []
        result.reserveCapacity(citiesByRegionByCountry.count)
        for (code, regionsDict) in citiesByRegionByCountry {
            let regions: [NymCountry.Region] = regionsDict
                .map { regionName, citiesSet in
                    let cities = citiesSet.sorted {
                        $0.localizedCaseInsensitiveCompare($1) == .orderedAscending
                    }
                    return NymCountry.Region(name: regionName, cities: cities)
                }
                .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
            result.append(NymCountry(name: code, code: code, regions: regions))
        }
        result.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        return result
    }
}

// MARK: - Prebundled Servers Loading

private extension GatewayStateManager {
    func loadGatewayStore() {
        autoreleasepool {
            guard let raw = gatewayStoreRaw,
                  let loaded = GatewayNodeStore(rawValue: raw)
            else { return }
            gatewayStore = loaded
            entry = loaded.entry
            exit = loaded.exit
            vpn = loaded.vpn
            updateCountriesFromGateways()
        }
    }

    func loadPrebundledServersIfNecessary() {
        guard entry.isEmpty || exit.isEmpty || vpn.isEmpty else { return }
        guard let entryURL = Bundle.main.url(forResource: "gatewaysEntry", withExtension: "json"),
              let exitURL = Bundle.main.url(forResource: "gatewaysExit", withExtension: "json"),
              let vpnURL = Bundle.main.url(forResource: "gatewaysVpn", withExtension: "json")
        else {
            logger.error("No prebundled gateway JSON files found in main bundle")
            return
        }

        autoreleasepool {
            do {
                let prebundledEntry = try loadPrebundledServers(from: entryURL)
                let prebundledExit = try loadPrebundledServers(from: exitURL)
                let prebundledVpn = try loadPrebundledServers(from: vpnURL)

                gatewayStore.entry = prebundledEntry
                gatewayStore.exit = prebundledExit
                gatewayStore.vpn = prebundledVpn

                entry = prebundledEntry
                exit = prebundledExit
                vpn = prebundledVpn

                updateCountriesFromGateways()

                logger.info("Loading prebundled servers")
                logger.info("entry: \(gatewayStore.entry.count)")
                logger.info("exit: \(gatewayStore.exit.count)")
                logger.info("vpn: \(gatewayStore.vpn.count)")
            } catch {
                logger.error("\(error.localizedDescription)")
            }
        }
    }

    // swiftlint:disable:next function_body_length
    func loadPrebundledServers(from fileURL: URL) throws -> [GatewayNode] {
        let data = try Data(contentsOf: fileURL)

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let decodedString = try container.decode(String.self)

            let formatter = ISO8601DateFormatter()
            formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let date1 = formatter.date(from: decodedString) {
                return date1
            }

            let formatter2 = ISO8601DateFormatter()
            if let date2 = formatter2.date(from: decodedString) {
                return date2
            }

            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Bad ISO8601 date: \(decodedString)"
            )
        }

        let nodes = try decoder.decode(PrebundledNodeList.self, from: data)
        return nodes.map { node in
            let perfV2 = node.performanceV2
            let performance = GatewayNodePerformance(
                lastUpdated: perfV2?.lastUpdatedUTC,
                score: perfV2.map { mapScore(from: $0.score) } ?? .noScore,
                mixnetScore: perfV2.map { mapScore(from: $0.mixnetScore) } ?? .noScore,
                load: perfV2.map { mapScore(from: $0.load) } ?? .noScore,
                uptime: perfV2?.uptimePercentageLast24Hours ?? 0
            )

            let asn = GatewayNodeASN(
                asn: node.location.asn?.asn ?? "",
                asnName: node.location.asn?.name ?? "",
                type: node.location.asn.map { mapASNType(from: $0.kind) } ?? .other
            )

            var gatewayNodeLocation: GatewayNodeLocation?
            if let code = node.location.twoLetterISOCountryCode,
               let latitude = node.location.latitude,
               let longitude = node.location.longitude,
               let city = node.location.city,
               let region = node.location.region {
                gatewayNodeLocation = GatewayNodeLocation(
                    twoLetterIsoCountryCode: code,
                    latitude: latitude,
                    longitude: longitude,
                    city: city,
                    region: region,
                    asn: asn
                )
            }
            let bridges = mapBridgeInfo(from: node.bridges)
            return GatewayNode(
                id: node.identityKey,
                location: gatewayNodeLocation,
                performance: performance,
                mixnetScore: perfV2.map { mapScore(from: $0.score) } ?? .noScore,
                name: node.name,
                description: node.description,
                buildVersion: node.buildInformation?.buildVersion,
                ipv4s: node.ipAddresses?.ipv4s ?? [],
                ipv6s: node.ipAddresses?.ipv6s ?? [],
                bridges: bridges
            )
        }
    }

    func mapBridgeInfo(from bridges: PrebundledBridges?) -> GatewayBridgeInformation? {
        guard let bridges else { return nil }
        let transports: [GatewayBridgeParameters] = bridges.transports.compactMap { transport in
            switch transport.transportType {
            case .quicPlain:
                let args = transport.args
                let host: String? = args.host.isEmpty ? nil : args.host
                return .quicPlain(
                    GatewayQuicClientOptions(
                        addresses: args.addresses,
                        host: host,
                        idPubkey: args.idPubkey
                    )
                )
            }
        }
        return GatewayBridgeInformation(version: bridges.version, transports: transports)
    }
}

// MARK: - GatewayWorkerActor (iOS)

#if os(iOS)
private enum WorkerState {
    case initial
    case loading(Task<NymGatewayCache, Error>)
    case ready(NymGatewayCache)
}

private actor GatewayWorkerActor {
    private let configurationManager: ConfigurationManagerClient
    private let logger = Logger(label: "GatewayWorkerActor")
    private var state = WorkerState.initial

    init(configurationManager: ConfigurationManagerClient) {
        self.configurationManager = configurationManager
    }

    func reset() {
        switch state {
        case .initial:
            break
        case let .loading(task):
            task.cancel()
            state = .initial
        case .ready:
            state = .initial
        }
    }

    func fetchGateways() async throws -> (entry: [GatewayNode], exit: [GatewayNode], vpn: [GatewayNode]) {
        let cache: NymGatewayCache

        switch state {
        case .initial:
            let task = Task<NymGatewayCache, Error> { [configurationManager] in
                let networkName = await configurationManager.networkEnv()?.networkName()
                Logger(label: "GatewayWorkerActor").info("Setup gateway cache with \(String(describing: networkName))")
                let offlineMonitor = await NymOfflineMonitor()
                let env = await configurationManager.networkEnv()
                return try await NymGatewayCache(
                    userAgent: .appUserAgent,
                    environment: env ?? .newWithMainnetFallback(),
                    offlineMonitor: offlineMonitor
                )
            }
            state = .loading(task)
            do {
                cache = try await task.value
                state = .ready(cache)
            } catch {
                state = .initial
                if !(error is CancellationError) {
                    logger.error("Failed to initialize gateway cache: \(error)")
                }
                throw error
            }
        case let .loading(task):
            cache = try await task.value
        case let .ready(cachedStore):
            cache = cachedStore
        }

        let entryNodes = try await cache.getGateways(gwType: .mixnetEntry)
        let exitNodes = try await cache.getGateways(gwType: .mixnetExit)
        let vpnNodes = try await cache.getGateways(gwType: .wg)

        return (
            entryNodes.map { GatewayNode(with: $0) },
            exitNodes.map { GatewayNode(with: $0) },
            vpnNodes.map { GatewayNode(with: $0) }
        )
    }
}
#endif

// MARK: - Prebundled JSON Models

private struct PrebundledNodeElement: Codable, Sendable {
    let identityKey: String
    let name: String
    let description: String?
    let location: PrebundledLocation
    let ipAddresses: [String]?
    let performanceV2: PrebundledPerformanceV2?
    let buildInformation: PrebundledBuildInformation?
    let bridges: PrebundledBridges?

    enum CodingKeys: String, CodingKey {
        case identityKey = "identity_key"
        case name, description, location
        case ipAddresses = "ip_addresses"
        case performanceV2 = "performance_v2"
        case buildInformation = "build_information"
        case bridges
    }
}

private struct PrebundledLocation: Codable, Sendable {
    let twoLetterISOCountryCode: String?
    let latitude, longitude: Double?
    let city, region: String?
    let asn: PrebundledAsn?

    enum CodingKeys: String, CodingKey {
        case twoLetterISOCountryCode = "two_letter_iso_country_code"
        case latitude, longitude, city, region, asn
    }
}

private struct PrebundledAsn: Codable, Sendable {
    let asn, name, domain, route: String
    let kind: PrebundledKind
}

private enum PrebundledKind: String, Codable, Sendable { case other, residential }

private struct PrebundledPerformanceV2: Codable, Sendable {
    let lastUpdatedUTC: Date
    let score, mixnetScore, load: PrebundledLoad?
    let uptimePercentageLast24Hours: Double

    enum CodingKeys: String, CodingKey {
        case lastUpdatedUTC = "last_updated_utc"
        case score, load
        case mixnetScore = "mixnet_score"
        case uptimePercentageLast24Hours = "uptime_percentage_last_24_hours"
    }
}

private enum PrebundledLoad: String, Codable, Sendable { case high, low, medium, offline }

private struct PrebundledBuildInformation: Codable, Sendable {
    let buildVersion: String?
    enum CodingKeys: String, CodingKey {
        case buildVersion = "build_version"
    }
}

private struct PrebundledBridges: Codable, Sendable {
    let version: String
    let transports: [PrebundledTransport]
}

private struct PrebundledTransport: Codable, Sendable {
    let transportType: PrebundledTransportType
    let args: PrebundledArgs
    enum CodingKeys: String, CodingKey {
        case transportType = "transport_type"
        case args
    }
}

private enum PrebundledTransportType: String, Codable, Sendable {
    case quicPlain = "quic_plain"
}

private struct PrebundledArgs: Codable, Sendable {
    let addresses: [String]
    let host: String
    let idPubkey: String
    enum CodingKeys: String, CodingKey {
        case addresses, host
        case idPubkey = "id_pubkey"
    }
}

private typealias PrebundledNodeList = [PrebundledNodeElement]

// MARK: - Score/ASN mapping helpers

private func mapScore(from load: PrebundledLoad?) -> GatewayNodeScore {
    switch load {
    case .high:
        .high
    case .medium:
        .medium
    case .low:
        .low
    case .offline, .none:
        .offline
    }
}

private func mapASNType(from kind: PrebundledKind) -> GatewayNodeASNType {
    switch kind {
    case .residential:
        .residential
    case .other:
        .other
    }
}

// MARK: - IP address helpers

private extension Array where Element == String {
    var ipv4s: [String] { filter { $0.contains(".") } }
    var ipv6s: [String] { filter { $0.contains(":") } }
}
