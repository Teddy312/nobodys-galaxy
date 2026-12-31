"""One faction cockpit render into its 360x780 pixel art: export.py with that faction's
rim colour, and less contrast on the two pale ones.

    python hulls_export.py FACTION SIZE /tmp/r.png ../../art/cockpits/FACTION_SIZE.png

A "bridge" is saved as FACTION_capital.png, which Shipyard.cockpit() looks for.
"""
import pathlib, sys

faction, _size, source, out = sys.argv[1:5]
code = (pathlib.Path(__file__).parent / 'export.py').read_text()
rim = {'mandate': '(255,214,150)', 'meridian': '(190,225,255)', 'clans': '(225,190,140)',
       'choir': '(200,70,80)', 'verdant': '(190,160,235)'}[faction]
code = code.replace('(150, 190, 235)', rim)
if faction in ('meridian', 'mandate'):
    code = code.replace('** 1.18', '** 1.12').replace('* .55\ntone', '* .35\ntone')
if faction == 'mandate':
    code = code.replace('* 1.28', '* 1.05')
sys.argv = ['export', source, out]
exec(code, {})
