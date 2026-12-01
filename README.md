# PharmaPOS

Dark-theme Flutter pharmacy POS: camera barcode in/out, search, suppliers, rent & expenses,
profit analytics and a budget-basket Profit Advisor. Data is stored on the phone (SQLite).

## Get the APK with GitHub Actions
1. Create a GitHub repo and push this folder (the `lib/`, `pubspec.yaml`, `.github/` etc.).
2. Open the repo, then **Actions > Build Android APK** (it runs on every push, or press *Run workflow*).
3. When it finishes, open the run and download **PharmaPOS-apk** under *Artifacts*. Unzip it and install `PharmaPOS.apk`.

The workflow generates the `android/` folder itself, adds the camera permission, and builds a release APK.

## Using it
- **Stock tab**: Add product, or *Scan IN* / *Scan OUT* to add or remove stock by camera. You can also type a name or barcode.
- **Sell tab**: scan or search, adjust quantities, add a discount, checkout. USB/Bluetooth scanners work too (they type the code and press Enter).
- **Advisor tab**: enter the customer's budget (e.g. 500). It shows a *Max profit* basket and a *Balanced* basket, and what each earns.
  Medicines the customer asked for can be locked in; same-generic higher-margin alternatives are suggested.
  Rx-only and expired items are never added automatically.
- **Reports tab**: revenue, gross and net profit, daily chart, top products, expenses, stock value, supplier dues.
- Top-right icons: **Suppliers** (dues, payments) and **Expenses & rent**.
