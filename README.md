# PiHome website

The static site and Raspberry Pi installer for [PiHome](https://pihome.thatalexguy.dev). The [dashboard repository](https://github.com/devalexwhite/pihome) publishes the ARM64 releases used by the installer.

## Local preview

Run `python3 -m http.server 8080 --directory public` and open http://localhost:8080. No build step is needed. Check the installer syntax with `sh -n public/install.sh`.

The GIFs show six seconds of the Rust dashboard at 800 × 480 and 10 fps using sample data. Each has a matching PNG for paused previews and reduced motion. Font licenses are included in `public/`.

## Deployment

The Cloudflare Worker is named `pihome`. Check the site with `cf deploy public --dry-run` and deploy manually with `cf deploy public` if needed. Review changes to `public/install.sh` carefully because visitors run that file directly on their devices.
