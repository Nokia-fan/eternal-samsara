"""Apply checked print corrections after older catalog or PDF inputs have been parsed.

Only reviewed fields take precedence. A null reprint_of removes an incorrect alias.
Other nullable fields remain explicit for round-trip consistency. A missing record is restored only from a complete row.
The older source catalogs and original images remain usable as evidence.
"""
import json
from pathlib import Path

CORRECTIONS = Path(__file__).with_suffix(".json")
REQUIRED = {"id", "name", "type", "cost", "effect", "ap", "dp"}


def apply(rows, group, reprints=None):
    changes = json.loads(CORRECTIONS.read_text(encoding="utf-8"))[group]
    index = {row["id"]: row for row in rows}
    if len(index) != len(rows):
        raise ValueError(f"{group} 输入印号重复")
    for cid, fields in changes.items():
        if cid not in index:
            if not REQUIRED.issubset(fields) or fields["id"] != cid:
                raise ValueError(f"{group} 缺少待校勘的实卡 {cid}，请先核查源表")
            index[cid] = {}
            rows.append(index[cid])
        for field, value in fields.items():
            if value is None and field == "reprint_of":
                index[cid].pop(field,None)
            else:
                index[cid][field] = value
        if reprints is not None:
            target = index[cid].get("reprint_of")
            if target:
                reprints[cid] = target
            else:
                reprints.pop(cid,None)


def merge_catalog(rebuilt, existing):
    # catalog_cards.json also serves as the residual list after prior promotions.
    # A residual run must not delete the existing classic and starter pools.
    index = {row["id"]: row for row in existing}
    for row in rebuilt:
        index[row["id"]] = row
    return list(index.values())
