# Hostel Management - Flutter frontend

One Flutter app for every role. After sign-in the bottom bar changes by role.

| Role | Tabs |
|---|---|
| Student | Home, Search, Requests, Profile |
| Student Coordinator / Faculty (Student Affairs) | Approvals, Search, Profile |
| Hostel Warden | Dashboard (inside / outside, gate activity), Search, Profile |
| Gate Guard | Scan (camera barcode scanner), Logs, Profile |
| Super Admin | Overview (JWT key rotation, data details), Users & roles, Audit logs, Profile |

## Run

```bash
cd frontend
flutter pub get
flutter run
```

Login is in demo mode: pick a role and tap **Log In**. No backend is needed yet.

## Connect the Spring Boot API

The screens talk only to `lib/data/mock_store.dart`. Replace each method's body with an HTTP call
to the Spring Boot backend (JWT in the `Authorization` header) and the UI keeps working.

## Design

Colours and layout follow the reference design: `#F6F6F6` background, white cards, lime `#E5FB76`
accent for the selected chip and primary button, black pill for the selected bottom-bar tab.
The hostel photo is a gradient placeholder in `lib/widgets/hostel_hero_card.dart`; swap in
`Image.network` or an asset when real photos exist.
