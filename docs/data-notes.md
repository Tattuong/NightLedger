# NightLedger data notes

Dream text, dates, moods, symbols and favorites, the coin balance, shop selections and unlocks are saved on this device. This project has no account system, ad SDK, analytics SDK or personal-data backend. The app does not synchronize content between devices. Clearing app storage or uninstalling removes local data and consumable coins.

NightLedger checks purchase availability at `https://api2.blwsmartware.net/N335.json`. The app sends a GET request for a purchase flag without attaching personal entries. The endpoint receives ordinary network metadata. Google Play handles payments when enabled. A local purchase-token digest prevents duplicate credit on this installation. Permanent products can be checked through Google Play when configured. Client-side checks cannot replace server reconciliation.

Review the final developer identity, contact information, processing by the configured endpoint and the published privacy policy before distribution.

The optional copy tool writes user-selected content to the system clipboard.
