# Opportunity Equity Engine — ASP.NET Core App Service frontend

This is the ASP.NET Core (.NET 10) frontend for the Opportunity Equity Engine prototype. It serves the static student workspace from `wwwroot/` and a small set of endpoints for health checks and the signed-in session.

Azure App Service Authentication (Easy Auth) is the source of truth for the signed-in account. The frontend does not contain a hard-coded user profile, a password form, or an identity provider SDK.

## Prototype features

- A profile-first dashboard with transparent match scores and reasons.
- Searchable, filterable opportunities with detail views and official-source links.
- Saved opportunities with a next action and a deadline view.
- A small review queue that shows the publish-quality workflow.
- Responsive desktop and mobile layouts, with a light/dark appearance toggle and English, French, and Chinese interface text.

The opportunity catalog and review queue are **sample records**. The detail view says so. Current eligibility, dates, costs, and application requirements must always be confirmed on the linked official source.

## Run locally

Requirements: the [.NET 10 SDK](https://dotnet.microsoft.com/download).

```powershell
dotnet run --project src/OpportunityEquityEngine.Web
```

Open the address printed in the console. The catalog, dashboard, and profile screens work locally. Sign-in does not, because Easy Auth runs only inside App Service.

## Endpoints

| Route | Method | Purpose |
|---|---|---|
| `/health` | GET | Health check used by App Service. Returns `{"status":"ready"}`. |
| `/healthz` | GET | Same response as `/health`. |
| `/api/auth/session` | GET | Returns the signed-in user, or `{"authenticated":false}` when no principal is present. |
| `/api/auth/logout` | POST | Redirects to `/.auth/logout`, then back to `/`. |
| `/auth/logout` | GET | Same redirect as the POST route above. |

`/api/auth/session` reads the `X-MS-CLIENT-PRINCIPAL` header that App Service adds after sign-in. It returns:

```json
{
  "authenticated": true,
  "user": { "name": "…", "email": "…", "provider": "…", "subject": "…" }
}
```

## Sign-in

The sign-in panel starts a login by sending the browser to `/.auth/login/{provider}`. The buttons use these provider names:

| Button | Provider name | Easy Auth configuration |
|---|---|---|
| Google | `google` | Configured when `google_client_id` and a Key Vault reference for the Google client secret are both set |
| Microsoft | `aad` | Entra App Registration created by `terraform/` |
| Facebook | `facebook` | Configured when `facebook_app_id` is set |
| GitHub | `github` | **Not yet configured** in `terraform/`; the button needs a matching provider before it works |
| Apple | `apple` | Configured when `apple_client_id` is set |
| X | `x` | Configured when `x_consumer_key` is set |

Instagram is shown as a disabled placeholder. See the [Terraform README](../../terraform/README.md) for the settings, secrets, and callback URLs for each provider.

## Where data is stored

Matching preferences and saved opportunities are stored in the browser's `localStorage`, not on the server. Each key is scoped to the signed-in account's subject:

```text
oee-account-v2:<subject>:<key>
```

Signed-out visitors use the `guest` scope. Clearing site data, or signing in from another browser, starts with empty preferences. Nothing in this prototype sends student profile data to a backend.
