# Frontier 0.9.8.1 — Workflow & Layout Repair (test build)

**Base:** Frontier 0.9.8 (`da823be5c05eeb917eeef37ca92f188b7360dcbd`).
This is a delta. Install over 0.9.8, not directly over 0.9.7. No database migration or gameplay balancing change is included.

## What changed

- Removed the shared script that automatically moved navigation buttons and injected search elements as grid siblings. The shared code now only groups explicitly provided page descriptors. Shared CSS no longer overrides host navigation or layout.
- Character ledger: explicit two-column positioning, independent scroll areas, unbreakable refresh control, visible task-based home and clearly grouped sections.
- Property: task-oriented home, distinct placed-furniture management/catalogue, member roster, online player ID invitation, guest/worker/builder/custom access, review and edit existing individual permissions, confirmation for removing members. Ownership and abandonment are in Settings, not Members. Property server remains authoritative; UI prevents granting unavailable rights. Owners still use their existing ownership rules.
- Business: native page groups and task cards so a new owner can locate establishments, staff, stock, trade and finance. Hospitality opens into venue operations for managers, offers recommendations based on configuration/entrance/seating/stock/menu/open state, separates service, preparation, supplies, menu, staff, events and records. Manual/automatic service settings move into a dedicated disclosure. Menu entry details are collapsible. Fixed a missing translation helper in customer-profile revenue rendering.
- Transport: owned mount register first, separated riding/transfer and care tasks, first-saddle guidance and advanced genetics below normal controls; existing purchase/rental showroom remains available. Wagon setup and deployment explained separately; draft-team picker requires distinct horses and highlights missing setup. Assignment count included in existing registry query rather than one query per wagon. Server still validates the actual team.
- Banking: task shortcuts from account overview; preserved statements and existing financial workflows.
- Employment, sheriff and outlaw: explicit task groups in their own navigation containers, retaining available actions and permission filtering.
- Production: action-oriented tab labels.
- Added German translations for the new copy. No changes to dedicated shop or purchasing interfaces. Other resources no longer receive shared automatic layout modification; their existing native layouts are retained rather than falsely claiming each received a bespoke redesign.

## Install / test

1. Back up the current resources. Extract the patch into the existing server directory so that the included paths replace the matching 0.9.8 files.
2. Restart the server once (or restart the affected resources in dependency-safe order while no players are using transport/property/business menus).
3. Test at least the following in both German and English: TAB character ledger at 720p and 1080p; camp Members invite/edit/remove and Settings ownership; furniture placed vs catalogue; saloon venue overview, setup, serve, kitchen, sales/customer types; owned horse and wagon assignment; jobs, sheriff/outlaw and bank navigation.
4. Existing actions, role checks and server permissions remain authoritative. Do not remove any files not included in this delta.

## Verification

26 existing Lua mock tests, 8 JavaScript mock/static tests, and changed Lua syntax checks passed in the development workspace. The updated Chromium browser regression harness covers character grid dimensions and non-overlap at 1280x720, 1600x900 and 1920x1080 in both languages and the member form, venue and transport navigation. **It could not be executed here because the local Chromium executable is missing. A cloud browser was unavailable for this private workspace. Actual RedM rendering is not verified.** Keep as a test branch until that check is complete.
