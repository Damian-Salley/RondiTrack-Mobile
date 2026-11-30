# Assignment 12.2 evidence

| Requirement | Evidence |
| --- | --- |
| Backend privacy and ownership mutations | [Backend draft PR and captured assertion output](https://github.com/Damian-Salley/RondiTrack/pull/10) |
| Invalid notification route mutation | [Failing output](push-route-failure.txt). The focused test passed after restoration. |
| EXIF clearing mutation and GPS fixture | [Failing output](exif-clearing-failure.txt). The restored test confirms the input JPEG had GPS EXIF and the output JPEG has none. |
| Release script missing signing file | [Refusal output](release-missing-key.txt) |
| Locked package publication ages | [Audit](dependency-age.txt) |
| Git history filename check | [Mobile output](credential-history.txt) |
| Server-stored photo size and EXIF | [Verified local API round-trip](proof-api-round-trip.txt). The distributed camera demonstration is still pending. |
| Flavours side by side and version label | The hosted Android job captures all three debug flavours on one emulator and the installed version in Profile. See the Android evidence artifact linked in the PR. |
| Real notification and closed-app tap | Awaiting staging Firebase and Android device verification. |
| Green tagged release, verified artifacts, signs and symbols | Awaiting upload key, staging configuration and Sentry/App Distribution credentials. |
| Android rejects debug-signed update | Awaiting a verified upload-key-signed APK on an Android device. |
| Reviewer email installation and sign-in | Awaiting authorized distribution and reviewer confirmation. |
| Staging Demo Day recording | Outstanding manual evidence. Damian will record the Demo Day journey later using the distributed staging APK and synthetic data. |
