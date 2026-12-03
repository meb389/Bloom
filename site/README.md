# Brew Journal marketing site

Plain static HTML/CSS/JS, no build step. Colors match `Bloom/Theme/Theme.swift`.

| Page | File |
|---|---|
| Home | `index.html` |
| Privacy Policy | `privacy.html` |
| Terms of Service | `terms.html` |
| Support | `support.html` |

## Before launch

- Set `APP_STORE_URL` at the top of `main.js` once the app has an App Store link. Until then the download buttons say "Coming soon to the App Store".
- Contact email is `support@brewjournalapp.com` (swapped in 2026-12-02).
- Screenshots in `img/` are 640px-wide JPEGs made from `AppStoreAssets/raw/`. Re-export them if the app's screens change.

## Preview locally

```bash
python3 -m http.server 8742 --directory Bloom/site
```

## Deploy to S3

```bash
aws s3 sync Bloom/site s3://YOUR-BUCKET --delete --exclude "README.md"
```

If CloudFront is in front of the bucket, clear its cache after deploying:

```bash
aws cloudfront create-invalidation --distribution-id YOUR-DISTRIBUTION-ID --paths "/*"
```
