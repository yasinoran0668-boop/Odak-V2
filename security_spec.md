# Odak Firestore Security Specification (Phase 0)

## Data Invariants
1. Every document lives under `/users/{userId}` and requires `request.auth != null && request.auth.uid == userId`.
2. Writes require `request.auth.token.email_verified == true`.
3. Every subcollection verifies parent document ownership via `get(/databases/$(database)/documents/users/$(userId)).data.ownerId == request.auth.uid` (Master Gate).
4. Every document includes `ownerId == request.auth.uid`, which is immutable on update.
5. Every `create` and `update` enforces strict key allowlists (`hasAll` + `hasOnly` on create; `affectedKeys().hasOnly(...)` on update) and server timestamps (`request.time`).
6. Every `list` query explicitly enforces `resource.data.ownerId == request.auth.uid`.
7. All strings, maps, and arrays have strict `.size()` bounds to prevent resource exhaustion.

## Dirty Dozen Adversarial Payloads (Must All Return PERMISSION_DENIED)
1. Unauthenticated read/write to `/users/uid1/notes/n1`.
2. Cross-tenant write by `uid2` to `/users/uid1/notes/n1` even with `ownerId: "uid2"`.
3. Identity spoofing on create: `uid1` creates `/users/uid1/notes/n1` with `ownerId: "uid2"`.
4. Shadow field injection on create: `uid1` includes `{ isAdmin: true }` in `/users/uid1/settings/main`.
5. Shadow field injection on update: `uid1` updates `/users/uid1` adding `{ role: "admin" }`.
6. Timestamp tampering: `uid1` sets `createdAt` or `updatedAt` to a past client timestamp instead of `request.time`.
7. Immutable field overwrite: `uid1` attempts to change `createdAt` or `ownerId` on `/users/uid1/goals/g1`.
8. Unverified email write: user with `email_verified: false` tries to write `/users/uid1/dailyLogs/2026-12-29`.
9. Path ID poisoning: `uid1` tries to write `/users/uid1/notes/bad..id` or a 500-char ID.
10. Resource exhaustion / Value poisoning: `uid1` writes a 100KB `body` to `notes` or negative `workSeconds: -50` to `dailyLogs`.
11. Unscoped list attempt or listing root `/users` collection.
12. Unbounded array injection: `uid1` sends 500 items inside `priorities` on `/users/uid1/intentions/2026-12-29`.
