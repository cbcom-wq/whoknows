# Throwaway concept helper: installs MakeHuman asset packs (CC0) into MPFB's user data.
#   set BLENDER_USER_RESOURCES to the isolated folder MPFB is installed in, then:
#   blender -b --disable-autoexec --python mpfb_install_packs.py -- <zip> [<zip> ...]
import sys
from bl_ext.user_default.mpfb.services.assetservice import AssetService
from bl_ext.user_default.mpfb.services.locationservice import LocationService

target = LocationService.get_user_data()
for z in sys.argv[sys.argv.index("--") + 1:]:
    err = AssetService.fix_and_extract_asset_pack_zip(z, target)
    print("PACK", z, "->", target, "ERROR: " + err if err else "ok")
AssetService.update_all_asset_lists()
for sub in ("eyebrows", "eyelashes", "hair", "eyes", "skins", "proxymeshes"):
    print("ASSETS", sub, [p.stem for p in AssetService.list_mhclo_assets(sub)] if sub != "skins" else [p.stem for p in AssetService.list_mhmat_assets(sub)])
