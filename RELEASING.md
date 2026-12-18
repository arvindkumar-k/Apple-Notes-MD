# Releasing NoteMark

NoteMark ships outside the Mac App Store, as a DMG signed with a Developer ID certificate and notarized by Apple. The App Store is not an option: it requires the App Sandbox, and a sandboxed app can't control Notes through the Accessibility API, which is how NoteMark works. Payments go through Polar, not Apple.

A signed and notarized build opens on any Mac with no "unidentified developer" warning. It also keeps the same signature from one version to the next, so macOS remembers the Accessibility permission when people update. Ad-hoc builds lose it every time.

`scripts/build-dmg.sh` does the signing and notarization when two settings are present, and falls back to an ad-hoc build when they're not. Nothing below is needed to build NoteMark for yourself.

## One-time setup (by hand)

### 1. Join the Apple Developer Program

- Go to [developer.apple.com/programs/enroll](https://developer.apple.com/programs/enroll/) and sign in with the Apple Account you want NoteMark published under. It needs two-factor authentication.
- Enrol as an **Individual** (your own name is shown as the developer) or as an **Organization** (needs a D-U-N-S number, takes longer).
- Pay the yearly fee (US$99). Approval usually takes a few hours to two days.
- When it's done, note your **Team ID**: [developer.apple.com/account](https://developer.apple.com/account) › Membership details. It's 10 characters, like `AB12CD34EF`.

### 2. Create the Developer ID Application certificate

The easiest way is in Xcode:

1. Xcode › Settings › Accounts, add your Apple Account if it isn't there, select your team.
2. Click **Manage Certificates…**, then **+** › **Developer ID Application**.

Only the Account Holder of the team can create Developer ID certificates. Xcode puts the certificate and its private key in your login keychain.

Check it's there:

```sh
security find-identity -v -p codesigning
```

You should see a line like `"Developer ID Application: Your Name (AB12CD34EF)"`. Use that exact text (or the 40-character hash before it) as `CODESIGN_IDENTITY`.

Back up the certificate with its private key: Keychain Access › My Certificates, right-click it › Export, save as a password-protected `.p12` somewhere safe (not in this repo). If you lose the private key you have to make a new certificate, and Apple allows only a few.

The certificate is valid for 5 years. Apps signed while it was valid keep working after it expires, because the build has a secure timestamp.

### 3. Give notarytool a way to sign in

Pick one.

**App-specific password (simplest).** At [account.apple.com](https://account.apple.com) › Sign-In and Security › App-Specific Passwords, create one called "notarytool". Then store it in your keychain:

```sh
xcrun notarytool store-credentials "notemark" \
  --apple-id "you@example.com" \
  --team-id "AB12CD34EF"
```

It asks for the app-specific password (not your Apple Account password) and checks it with Apple before saving.

**App Store Connect API key (better for CI, or if you'd rather not use your Apple Account).** At [appstoreconnect.apple.com/access/integrations/api](https://appstoreconnect.apple.com/access/integrations/api), create a Team key with the Developer role and download the `.p8` file (you can only download it once). Then:

```sh
xcrun notarytool store-credentials "notemark" \
  --key ~/path/to/AuthKey_XXXXXXXXXX.p8 \
  --key-id "XXXXXXXXXX" \
  --issuer "xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"
```

Either way the credentials end up in your login keychain under the profile name `notemark`. That name is your `NOTARY_PROFILE`. Nothing secret goes in this repo.

### 4. Tell the build script

```sh
cp scripts/signing.env.example scripts/signing.env
```

and fill in your identity and profile name. `scripts/signing.env` is git-ignored. You can also pass the two values as environment variables instead:

```sh
CODESIGN_IDENTITY="Developer ID Application: Your Name (AB12CD34EF)" \
NOTARY_PROFILE="notemark" \
./scripts/build-dmg.sh
```

## Releasing a version

1. Bump `VERSION`, update the README if features changed, merge to `main`.
2. Run the tests: `swift test`.
3. Build: `./scripts/build-dmg.sh`. With the settings above it:
   - signs the app with the hardened runtime and a secure timestamp,
   - submits the app to Apple's notary service, waits, and staples the ticket to the app,
   - builds the DMG, signs it, notarizes it and staples it,
   - checks the result with `stapler validate` and `spctl`.
   If Apple rejects a submission the script prints Apple's log, which names the file and the problem.
4. Smoke test on a Mac that has never run NoteMark (or a fresh user account): download the DMG through a browser so it gets the quarantine flag, open it, drag NoteMark to Applications, open it. There should be no warning beyond "downloaded from the internet". Check that Accessibility access, search, templates and `@reminders` still work: the hardened runtime is on in signed builds and off in ad-hoc ones.
5. Publish: in [arvindkumar-k/NoteMark-releases](https://github.com/arvindkumar-k/NoteMark-releases), create a release tagged `v<version>` and attach `build/NoteMark-<version>.dmg`. Check for Updates reads that repo's latest release.

### Updating from an ad-hoc build

People who installed an ad-hoc build (0.1.3 and earlier) have to turn NoteMark's Accessibility access off and on again once after installing the first signed version, because the signature changed. Say so in the release notes. From then on updates keep the permission.

## Troubleshooting

| Message | Fix |
| --- | --- |
| `signing identity not found in your keychain` | The certificate or its private key isn't in the login keychain. Import your `.p12`, or create the certificate again (step 2). |
| `notarization needs a "Developer ID Application" identity` | You set an "Apple Development" or "Developer ID Installer" identity. Use the Developer ID Application one. |
| `notarytool can't use keychain profile` | Run `store-credentials` again (step 3). App-specific passwords stop working when you change your Apple Account password. |
| Notarization `Invalid`, log says "The signature does not include a secure timestamp" | Your Mac couldn't reach Apple's timestamp server while signing. Check the network and build again. |
| Notarization `Invalid`, log mentions a new agreement | Sign in at [developer.apple.com/account](https://developer.apple.com/account) and accept the latest Program License Agreement. |
| `spctl` says `rejected` after a successful notarization | Usually a stale build. Delete `build/` and run the script again. |
