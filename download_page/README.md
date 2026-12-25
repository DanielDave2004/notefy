# Notefy Download Page

A responsive static website built with HTML, CSS, and JavaScript. Its compact layout is inspired by the author’s Knovara and IDFrame Studio landing pages. It includes eight feature cards, light and dark modes, responsive navigation, connected Android installation steps, native FAQ accordions, and reduced-motion-aware scroll reveal.

## Project folder

Extract the ZIP into the Flutter project:

```
Notefy/
└── notefy/
    ├── android/
    ├── lib/
    ├── pubspec.yaml
    └── download_page/
        ├── index.html
        ├── styles.css
        ├── script.js
        ├── vercel.json
        ├── README.md
        ├── assets/
        │   ├── notefy-icon.png
        │   ├── notefy-favicon.png
        │   ├── notefy-light-list.webp
        │   ├── notefy-light-grid.webp
        │   ├── notefy-dark-list.webp
        │   └── notefy-dark-grid.webp
        └── downloads/
            └── Notefy.apk
```

## App showcase images

The landing page displays two authentic Notefy screenshots side by side in CSS phone frames: list view on the left and grid view on the right. The screenshots automatically match the website’s light or dark theme. All four images retain their supplied 691 × 1536 resolution.

- `assets/notefy-light-list.webp` — light-mode list view.
- `assets/notefy-light-grid.webp` — light-mode grid view.
- `assets/notefy-dark-list.webp` — dark-mode list view.
- `assets/notefy-dark-grid.webp` — dark-mode grid view.

Click either visible phone preview to open its matching full-size screenshot. To update the previews, replace the four WebP files. Use the same aspect ratio for the best alignment.

## Add your APK

Copy your existing release APK into the `downloads` folder and rename the copy to `Notefy.apk` (case-sensitive). The real APK is not included in this ZIP. Do not commit your private signing keys.

## Deploy to Vercel

1. Commit the download_page folder and APK to your Git repository if the APK fits the relevant file-size limits.
2. Import the repository into a separate Vercel project.
3. Set the Root Directory to `download_page` (or `notefy/download_page` if the repository contains the inner notefy folder).
4. Choose the Other framework preset and leave build/install commands unset. Serve the root folder as static output.
5. Deploy and verify the download link returns the real APK. Test installing on an Android device.

For a hosted preview, the download button checks the APK using a HEAD request. It disables the download if the file is missing, empty, or returned as HTML. A local file preview cannot reliably perform that check.

If the APK is too large for the repository or hosting service, upload it as a trusted release asset or to a separate file host, update the download URL, and account for cross-origin restrictions in the availability check.
