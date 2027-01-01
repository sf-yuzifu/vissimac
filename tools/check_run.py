"""Verify a saved network edit and a Vissim vehicle record from its test copy."""
import argparse
from pathlib import Path
import xml.etree.ElementTree as ET


def verify(before, saved, record, link, name):
    old, new = (ET.parse(path) for path in (before, saved))
    for selector in ('links/link', 'vehicleInputs/vehicleInput'):
        def ids(tree):
            return sorted(x.attrib['no'] for x in tree.findall(selector))
        if not ids(old) or ids(old) != ids(new):
            raise ValueError(f'Changed or missing objects: {selector}')
    key = f'links/link[@no="{int(link)}"]'
    if old.find(key).get('name') == name or new.find(key).get('name') != name:
        raise ValueError('Expected a persisted link rename')
    end = float(new.find('simulation').attrib['simPeriod'])
    last = 0
    rows = 0
    positions = {}
    moved = set()
    with record.open(encoding='utf-8-sig') as stream:
        for line in stream:
            if line.startswith('$VEHICLE:'):
                fields = line.strip().split(':',1)[1].split(';')
                break
        else:
            raise ValueError('No vehicle record header')
        indices = [fields.index(x) for x in ('SIMSEC','NO',r'LANE\LINK\NO','POS')]
        for line in stream:
            if not line.strip() or line.startswith('*'):
                continue
            values = line.strip().split(';')
            time, vehicle, lane_link, pos = (values[i] for i in indices)
            last = max(last, float(time))
            key = (vehicle, lane_link)
            if float(pos) > positions.setdefault(key,float(pos)) + 1:
                moved.add(vehicle)
            rows += 1
    if last < end or not moved:
        raise ValueError(f'Insufficient movement or incomplete output: {last}/{end}')
    return dict(seconds=last, rows=rows, vehicles=len({v for v,_ in positions}), moved=len(moved))


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    for item in ('before','saved','record'):
        parser.add_argument(item,type=Path)
    parser.add_argument('link',type=int)
    parser.add_argument('name')
    print(verify(**vars(parser.parse_args())))
