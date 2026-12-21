"""Run only in a disposable Android debug checkout."""
from pathlib import Path
from shutil import copyfile

def replace(file, old, new):
    path = Path("godot") / file
    data = path.read_text()
    if data.count(old) != 1:
        raise ValueError(file)
    path.write_text(data.replace(old, new))

copyfile("tools/store-demo/demo.gd", "godot/demo.gd")
replace("platform/platform_service.gd", "var billing := PurchaseService.new()",
        'var billing: PurchaseService = preload("res://demo.gd").new()')
replace("platform/platform_service.gd", "bridge if policy.android_iap else null", "null")
shop = "ui/panels/shop_page.gd"
replace(shop, 'var tabs := ["production", "upgrades"]',
        'button(bar, "TEST · 14", switch_to.bind("packages"), &"Accent")\n\t\tvar tabs := ["production", "upgrades"]')
replace(shop, 'row.button(dispatch.bind("purchase", product.id), product.price)',
        'row.button(dispatch.bind("purchase", product.id), product.price).disabled = product.owned')
replace(shop, 'button(body, tr("P_restore"), dispatch.bind("restore"))', 'pass')
replace("project.godot", 'config/name="Poop Clicker"', 'config/name="PoopClicker TEST"')
