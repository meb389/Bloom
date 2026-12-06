# Brew Journal marketing site

Plain static HTML/CSS/JS, no build step. Colors match `Bloom/Theme/Theme.swift`.

| Page | File |
|---|---|
| Home | `index.html` |
| Privacy Policy | `privacy.html` |
| Terms of Service | `terms.html` |
| Support | `support.html` |
| Shared brew | `r.html`, served at `/r` (see below) |
| App link setup | `.well-known/apple-app-site-association` |

## Shared brew links

The app's Share button makes links like `https://www.brewjournalapp.com/r#2.<brew>`. The brew is compressed into the part after `#`, which browsers never send to the server, so the site never sees it. Shared recipes use the same page with version 3 links (`/r#3.<recipe>`).

- **Links must stay under 334 characters.** Longer ones get split by Messages (and Apple's link detector generally): a preview of `/r`, then the rest as plain text. The app keeps links to 320 or less by dropping the least important details first.

- With Brew Journal installed, iOS opens the link in the app (a Universal Link), as allowed by `.well-known/apple-app-site-association`.
- Without it, `r.html` shows the brew and an App Store button. It reads the same format as `Bloom/Models/SharedBrew.swift`, so change both together.
- `r.html` goes to S3 as the key `r`, with no extension, because CloudFront serves the bucket directly and won't map `/r` to a file. The deploy steps below do this.
- Preview locally at `http://localhost:8742/r.html#2.…`.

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
aws s3 sync Bloom/site s3://brewjournalapp-site --delete --exclude "README.md" --exclude "r"
```

Upload the shared brew page as `/r`, and the app link file as JSON (Apple requires `application/json`):

```bash
aws s3 cp Bloom/site/r.html s3://brewjournalapp-site/r --content-type "text/html; charset=utf-8"
```

```bash
aws s3 cp Bloom/site/.well-known/apple-app-site-association s3://brewjournalapp-site/.well-known/apple-app-site-association --content-type application/json
```

Then clear the CloudFront cache so the change shows up right away:

```bash
aws cloudfront create-invalidation --distribution-id E1ZFLPFDO6TBLV --paths "/*"
```
