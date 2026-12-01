# Dolabi Setup Guide

```powershell
cd application/dolabi_app
flutter pub get
```

For local guest/demo use:

```powershell
flutter run -d windows
```

For Supabase:

```powershell
Copy-Item supabase.env.example.json supabase.env.json
flutter run -d chrome --dart-define-from-file=supabase.env.json
```

Never place a service-role key in `supabase.env.json` or Flutter sources.
