# Future / Parking Lot

Ideas, refactors and missing abstractions noticed during a build but out of the
current phase's scope. Add a line; don't implement. Review when speccing the
next feature.

| Date | From (feature/phase) | Item | Why it matters |
|---|---|---|---|
| 2026-12-08 | F02-P07 | Debug harness has no user labels (`SelectionRegressionMail.swift`), so the picker shows only pinned names there | Needs a few fixture labels to check pin/unpin of unpinned labels without a real account |
| 2026-12-08 | F02-P07 | Settings label picker is untested UI; reorder uses `onMove` on the pinned rows only | Add a UI test or extract the list logic if it grows |
| 2026-12-09 | F03 | Trash from Sent acts on the whole thread | Trash only the user's sent messages, leaving the rest of the thread in place |
