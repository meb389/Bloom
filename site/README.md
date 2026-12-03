# Brew Journal marketing site

Plain static HTML/CSS/JS, no build step. Colors match `Bloom/Theme/Theme.swift`.

| Page | File |
|---|---|
| Home | `index.html` |
| Privacy Policy | `privacy.html` |
| Terms of Service | `terms.html` |
| Support | `support.html` |

## Before launch

- `APP_STORE_URL` at the top of `main.js` is the app's App Store link. Set it to `null` and the download buttons say "Coming soon to the App Store".
- Contact email is `support@brewjournalapp.com` (swapped in 2026-12-02).
- Screenshots in `img/` are 640px-wide JPEGs made from `AppStoreAssets/raw/`. Re-export them if the app's screens change.

## Preview locally

```bash
python3 -m http.server 8742 --directory Bloom/site
```

## Deploy to S3

```bash
aws s3 sync Bloom/site s3://brewjournalapp-site --delete --exclude "README.md"
```

Then clear the CloudFront cache so the change shows up right away:

```bash
aws cloudfront create-invalidation --distribution-id E1ZFLPFDO6TBLV --paths "/*"
```
