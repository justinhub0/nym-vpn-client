# LegacyComponents

**Bridge target.** Houses visual primitives ported from the legacy
`UIComponents` / `Theme` packages so that new TCA features (currently the
anonymous-sign-up flow) can keep the existing visuals **without** importing
those legacy packages.

When the new sign-up Figma designs are implemented and these primitives are
no longer needed, delete this target wholesale:

1. Remove the `LegacyComponents` library + target from `modules/Package.swift`.
2. Delete `modules/Sources/LegacyComponents/`.
3. Drop the `LegacyComponents` dependency from any feature target that still
   lists it (none should, by then).

Everything in this folder is intentionally self-contained and depends only
on `Components` (for fonts / colors / spacing) and SwiftUI.
