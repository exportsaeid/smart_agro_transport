# Smart Agro Transport 1.1.0 — Security update

## Authentication changes

- Fresh installations no longer create an `admin / 123` account. The first launch asks the operator to create the administrator username and password.
- Existing databases are upgraded from schema version 8 to 9. The migration adds `password_change_required` to the `users` table and marks every existing account for a one-time password change.
- Existing invoice, shipment, customer, delivery, clearance, attachment, and other business records are not modified by this migration.
- An existing user authenticates with their current password once, then must choose a new password (minimum 8 characters). This preserves account ownership while requiring every account to rotate its credential.
- New passwords are stored as PBKDF2-HMAC-SHA256 hashes with a unique random 16-byte salt and 310,000 iterations. Plain-text legacy passwords remain usable only to complete the one-time migration; after a successful password change they are replaced by the hash.
- Biometric sign-in is disabled during migration and requires biometric-only authentication after it is explicitly enabled again.

## Sensitive settings

SMTP application passwords are moved from SharedPreferences to the platform secure-storage plugin on first read. The legacy preference is removed after migration. Email backup scheduling and file backup/restore behavior have not otherwise been changed.

Android Auto Backup is disabled for the app sandbox. The app's existing in-app backup feature is separate and remains unchanged.

## Android release signing

Release builds are no longer signed with the publicly-known debug key. To sign a production APK, create a private keystore and configure `android/key.properties` with `storeFile`, `storePassword`, `keyAlias`, and `keyPassword`. This file and keystore files are ignored by Git. Without this file, a release build is unsigned and is not suitable for distribution.

## Build steps

Run `flutter pub get`, then `flutter analyze` and `flutter test`. Test the upgrade using a copy of a real version-1.0 database before installing on production devices. Keep a separate verified backup before the first upgrade.

## Scope note

The backup/restore implementation was intentionally left unchanged in this release, as requested. Its legacy restore path should be reviewed in a separate change before relying on it to move databases between versions.
