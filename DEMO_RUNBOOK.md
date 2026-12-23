# GreenLoop demo runbook

This runbook is for a local development backend and a Flutter debug build. It does not create accounts or modify a production database.

## Start Django

In PowerShell, open the backend repository and activate its existing virtual environment:

```powershell
cd C:\Users\GreenLoop
.\venv\Scripts\Activate.ps1
$env:DEBUG = 'true'
$env:ALLOWED_HOSTS = 'localhost,127.0.0.1,10.0.2.2'
python manage.py migrate
python manage.py runserver 127.0.0.1:8000
```

Use the development database only. `migrate` applies schema migrations; it does not create demo users. Do not run it against a production database.

For an Android emulator, the backend can be reached at `http://10.0.2.2:8000`. For a physical Android device, connect the computer and device to the same trusted Wi-Fi network and use the computer's LAN IPv4 address, such as `http://192.168.1.20:8000`. The address is only an example; find the current one with `ipconfig`.

For a physical device, set `ALLOWED_HOSTS` for that run to include the computer's LAN IP alongside `localhost,127.0.0.1`, and bind Django to `0.0.0.0:8000`. For example:

```powershell
$env:ALLOWED_HOSTS = 'localhost,127.0.0.1,192.168.1.20'
python manage.py runserver 0.0.0.0:8000
```

The shell `DEBUG` override also avoids an unrelated inherited `DEBUG=release` value from breaking Django's boolean setting parser. It applies only to that PowerShell session. Keep local environment files private and do not paste their values into chat or commit them.

## Run Flutter on Android

In a second PowerShell window:

```powershell
cd C:\Users\greenloop_mobile
flutter devices
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000
```

Use the emulator URL above for an Android emulator. For a physical device, replace it with the computer's LAN IPv4 URL:

```powershell
flutter run --dart-define=API_BASE_URL=http://192.168.1.20:8000
```

The debug Android build permits local HTTP for this development flow. Release builds do not receive that debug-only setting. Use HTTPS for deployed backends.

## Check the connection

Open `http://127.0.0.1:8000/api/impact/` in a browser on the computer. A JSON response confirms the public impact endpoint is reachable from the computer. Then open the app's public home screen and check that its impact dashboard loads. This is a basic connectivity check; it does not prove that authenticated workflows work.

If the endpoint cannot be reached, confirm Django is still running, the URL points to the correct host, and Windows Firewall permits port 8000 on the trusted local network. Do not expose the development server to a public network.

## Demo accounts and walkthrough

Use demo accounts already prepared in the development database, or have the project team prepare them in an isolated development database. Credentials should be shared directly with the presenter and entered only on the device; do not add passwords to this repository or the runbook. No demo accounts are included or created here.

Suggested walkthrough:

1. **Consumer:** sign in with the prepared consumer account, open the profile, and browse the product catalog.
2. **Mitra:** sign in with the prepared mitra account, inspect pickup history and rewards, then open profile editing. If the profile location is locked, confirm the address and coordinates are read-only.
3. **Courier:** use an approved courier account to open the route dashboard, history, recap, and profile. A pending courier should remain on the approval screen until an admin approves it.
4. **Live Impact:** open the public home screen and confirm the displayed impact values come from `/api/impact/`.

For the courier walkthrough, prepare assigned pickups in the development database beforehand. Do not use production data for the demo.

## Show the full pickup flow at any time

Normally a courier can only start and finish a pickup inside its booked slot, and only within 100 m of the mitra. Demo mode lifts those rules for named accounts only. Every other account keeps the normal rules.

1. Before `runserver`, list one mitra and one courier. The names below come from `python manage.py seed_initial_data`:

   ```powershell
   $env:DEMO_ACCOUNTS = 'mitra02,kurir02'
   ```

2. Sign in as the mitra and book a pickup for **today**. Every slot is open, even ones that have passed.
3. Sign in as the admin and approve it. It is assigned to the demo courier, who must be approved and on duty.
4. Sign in as the courier, start the pickup, enter a weight, and finish it. GPS is not checked, and the screen says "Mode demo".
5. Sign in as the mitra again to show the new points.

You can repeat the flow as often as you like. Demo couriers never receive pickups from other mitras while the setting is on. Finished demo pickups still award real points and count in Live Impact. Leave `DEMO_ACCOUNTS` empty to turn demo mode off.

## Test scope note

The Flutter Phase 2 integration tests use a mocked HTTP client. They check UI and service behavior against scripted responses; they are not live Django end-to-end tests. `api_client_test.dart` also uses a local HTTP server for client transport checks, but that server does not run Django.
