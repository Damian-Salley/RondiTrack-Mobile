# Assignment 12.2 evidence

| Requirement | Evidence |
| --- | --- |
| Backend privacy and ownership mutations | [Backend draft PR and captured assertion output](https://github.com/Damian-Salley/RondiTrack/pull/10) |
| Invalid notification route mutation | [Failing output](push-route-failure.txt). The focused test passed after restoration. |
| EXIF clearing mutation and GPS fixture | [Failing output](exif-clearing-failure.txt). The restored test confirms the input JPEG had GPS EXIF and the output JPEG has none. |
| Release script missing signing file | [Refusal output](release-missing-key.txt) |
| Locked package publication ages | [Audit](dependency-age.txt) |
| Git history filename check | [Mobile output](credential-history.txt) |
| Server-stored photo size and EXIF | [Signed staging camera upload](signed-camera-proof.txt) and [verified local API round-trip](proof-api-round-trip.txt). |
| Flavours side by side and version label | The hosted Android job captures all three debug flavours on one emulator and the installed version in Profile. See the Android evidence artifact linked in the PR. |
| Real notification and closed-app tap | [Generic alert](fcm-signed-lockscreen.png), [secure lock screen with sensitive content hidden](fcm-signed-secure-lockscreen.png) and [cycle after tapping](fcm-signed-closed-tap.png). On signed staging 1.0.2 build 3, the Android 14 emulator registered its installation. With the app process stopped, the synthetic treasurer confirmed a payment over HTTPS. Android marked the alert `PRIVATE` and showed only the app name on the PIN-locked screen. Tapping the alert opened cycle 1 and fetched the confirmed status. |
| Signed release and symbol artifacts | [Verified v1.0.2 tagged workflow](https://github.com/Damian-Salley/RondiTrack-Mobile/actions/runs/46427098603), [signed APK and AAB](https://github.com/Damian-Salley/RondiTrack-Mobile/actions/runs/46427098603/artifacts/15385125374) and [separate symbols and maps](https://github.com/Damian-Salley/RondiTrack-Mobile/actions/runs/46427098603/artifacts/15383785871). Firebase App Distribution lists the staging APK. Sentry upload awaits project credentials. |
| Android rejects debug-signed update | [Android refusal output](release-signature-refusal.txt) from the signed staging release on API 34. |
| Reviewer email installation and sign-in | Awaiting authorized distribution and reviewer confirmation. |
| Staging Demo Day recording | Outstanding manual evidence. Damian will record the Demo Day journey later using the distributed staging APK and synthetic data. |
