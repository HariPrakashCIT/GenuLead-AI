#pragma once
// Copy to secrets.h (ignored). Use the legacy anon JWT, NEVER service_role.
#define WIFI_SSID "your-hotspot"
#define WIFI_PASS "your-password"
#define SUPABASE_URL "https://your-project-ref.supabase.co"
#define SUPABASE_ANON_KEY "your-anon-jwt"
#define DEVICE_ID "esp32-leg-01"
// Paste the PEM root CA that validates YOUR project's current TLS chain.
// Public certificate, not a credential. See README for verification instructions.
static const char SUPABASE_ROOT_CA[] = R"PEM(
-----BEGIN CERTIFICATE-----
REPLACE_WITH_VERIFIED_ROOT_CA
-----END CERTIFICATE-----
)PEM";
