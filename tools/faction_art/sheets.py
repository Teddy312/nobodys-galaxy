"""Labelled picture sheets for one faction: python3 sheets.py FACTION RENDER_DIR OUT_DIR"""
import os, sys
from PIL import Image, ImageDraw, ImageFont

FACTIONS = {
    'meridian': ('MERIDIAN COMBINE', (99, 220, 255), [
        ('1-small-and-medium', 'small, medium', [
            ('broker', 'Broker fighter', 'Small, about 25 m'), ('parcel', 'Parcel courier', 'Small, about 35 m'),
            ('warden', 'Warden security gunship', 'Medium, about 95 m'), ('dividend', 'Dividend freighter', 'Medium, about 180 m')]),
        ('2-large-and-capital', 'large, capital', [
            ('underwriter', 'Underwriter destroyer', 'Large, about 470 m'), ('bulkline', 'Bulkline tanker', 'Large, about 590 m'),
            ('chairman', 'Chairman carrier', 'Capital, about 1.6 km'), ('prospectus', 'Prospectus colony ship', 'Capital, about 2 km')]),
        ('3-stations-and-outposts', 'stations, outposts', [
            ('exchange', 'Exchange trade station', 'Station, about 900 m tall'), ('service_depot', 'Service depot', 'Station, about 1.1 km wide'),
            ('drill_rig', 'Mining rig on an asteroid', 'Outpost, about 450 m'), ('rest_stop', 'Fuel stop over a small moon', 'Outpost, about 500 m wide')]),
        ('4-hub', 'capital hub', [
            ('meridian_prime', 'Meridian Prime', 'Hub, about 4.6 km long'),
            ('meridian_prime_back', 'Meridian Prime from behind', 'Two spinning wheels, solar petals')])]),
    'clans': ('DRIFT CLANS', (232, 150, 80), [
        ('1-small-and-medium', 'small, medium', [('magpie', 'Magpie fighter', 'Small, about 25 m'), ('mule', 'Mule scout', 'Small, about 40 m'), ('mastiff', 'Mastiff gunship', 'Medium, about 100 m'), ('packrat', 'Packrat salvage ship', 'Medium, about 200 m')]),
        ('2-large-and-capital', 'large, capital', [('warhorse', 'Warhorse (two old warships welded together)', 'Large, about 520 m'), ('caravan', 'Caravan hauler', 'Large, about 660 m'), ('homestead', 'Homestead carrier', 'Capital, about 1.7 km'), ('wanderer', 'Wanderer family ark', 'Capital, about 2 km')]),
        ('3-stations-and-outposts', 'stations, outposts', [('swap_meet', 'Swap Meet station', 'Station, about 1 km wide'), ('breaker_yard', "Breaker's yard", 'Station, about 700 m'), ('hideout', 'Hidden den in an asteroid', 'Outpost, about 500 m'), ('moon_camp', 'Camp over a small moon', 'Outpost, about 450 m wide')]),
        ('4-hub', 'capital hub', [('moot', 'The Moot', 'Hub, about 4.2 km long'), ('moot_back', 'The Moot from behind', 'A ring of thirteen old hulls, patched sails')])]),
    'choir': ('THE CHOIR', (255, 92, 104), [
        ('1-small-and-medium', 'small, medium', [('cantor', 'Cantor fighter', 'Small, about 26 m'), ('echo', 'Echo courier', 'Small, about 35 m'), ('tenor', 'Tenor gunship', 'Medium, about 125 m'), ('psalm', 'Psalm freighter', 'Medium, about 200 m')]),
        ('2-large-and-capital', 'large, capital', [('dirge', 'Dirge destroyer', 'Large, about 510 m'), ('litany', 'Litany hauler', 'Large, about 640 m'), ('antiphon', 'Antiphon carrier', 'Capital, about 1.6 km'), ('refrain', 'Refrain colony ship', 'Capital, about 2 km')]),
        ('3-stations-and-outposts', 'stations, outposts', [('node', 'Node station', 'Station, about 1 km tall'), ('chorus', 'Chorus station', 'Station, about 850 m tall'), ('thorn', 'Thorn listening post', 'Outpost, about 650 m'), ('quiet_eye', 'The Quiet Eye over a small moon', 'Outpost, about 400 m')]),
        ('4-hub', 'capital hub', [('unison', 'Unison', 'Hub, about 4.8 km long'), ('unison_back', 'Unison from behind', 'Two rings of identical shards, held by light')]),
    ]),
    'verdant': ('VERDANT ACCORD', (197, 140, 255), [
        ('1-small-and-medium', 'small, medium', [('seedling', 'Seedling fighter', 'Small, about 28 m'), ('drifter', 'Drifter courier', 'Small, about 50 m'), ('thornback', 'Thornback gunship', 'Medium, about 110 m'), ('gourd', 'Gourd freighter', 'Medium, about 200 m')]),
        ('2-large-and-capital', 'large, capital', [('mantis', 'Mantis destroyer', 'Large, about 540 m'), ('orchard', 'Orchard hauler', 'Large, about 650 m'), ('worldtree', 'Worldtree carrier', 'Capital, about 1.8 km'), ('seedfall', 'Seedfall colony ship', 'Capital, about 2.1 km')]),
        ('3-stations-and-outposts', 'stations, outposts', [('lily', 'Lily station', 'Station, about 1 km wide'), ('greenhouse', 'Greenhouse station', 'Station, about 1 km tall'), ('lichen', 'Outpost grown over an asteroid', 'Outpost, about 500 m'), ('dewdrop', 'Dewdrop garden over a small moon', 'Outpost, about 480 m wide')]),
        ('4-hub', 'capital hub', [('heartwood', 'Heartwood', 'Hub, about 5 km long'), ('heartwood_back', 'Heartwood from behind', 'Two woven rings, leaves to drink the sun')]),
    ]),
}


def font(size):
    return ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', size)


faction, renders, out = sys.argv[1:4]
title, tint, sheets = FACTIONS[faction]
os.makedirs(out, exist_ok=True)
for name, subtitle, items in sheets:
    sheet = Image.new('RGB', (1200, 110 + 900 * len(items)), (7, 10, 20))
    draw = ImageDraw.Draw(sheet)
    draw.text((36, 30), title + '  ' + subtitle, font=font(46), fill=tint)
    for i, (file, label, size) in enumerate(items):
        y = 110 + 900 * i
        sheet.paste(Image.open(os.path.join(renders, file + '.png')), (0, y))
        draw.text((36, y + 14), label, font=font(40), fill=(232, 226, 210), stroke_width=4, stroke_fill=(7, 10, 20))
        draw.text((36, y + 66), size, font=font(30), fill=(170, 166, 160), stroke_width=4, stroke_fill=(7, 10, 20))
    sheet.save(os.path.join(out, name + '.png'))
