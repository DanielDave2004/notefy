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
        │   └── app-preview.png
        └── downloads/
            └── Notefy.apk
```

## Add your app preview

Replace `assets/app-preview.png` with your actual PNG screenshot or showcase image, keeping the same filename. The placeholder is a transparent PNG sized 1200 × 900; it is not a mockup of the app. For the best fit, use a 4:3 showcase image. Other aspect ratios, including portrait screenshots, will fit without cropping.

No HTML or CSS changes are necessary if the new screenshot uses the same filename. If you use another image format, update the image source in index.html.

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
