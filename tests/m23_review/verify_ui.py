#!/usr/bin/env python3
"""只读核查 pack_review/arena.gd 实际触控记录，终态判据独立保存。"""
import argparse
import json
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parent
ZONES = dict(h='hand', g='grave', e='extra', s='stone', b='formation', r='removed',
             t='deck', l='hp', m='magic', used='summoned', charged='charged',
             f='mana', marks='counters', units='units')
FIELD = {'a': '攻', 'd': '防'}


def rows(name, count):
    table = {}
    for line in (ROOT / name).read_text(encoding='utf-8').splitlines()[1:]:
        if not line.strip():
            continue
        key, *fields = line.split('|')
        if len(fields) != count or key in table:
            raise ValueError(f'{name} 的 {key} 重复或列数错误')
        table[key] = fields
    return table


def describe(value):
    if isinstance(value, bool):
        return str(int(value))
    if isinstance(value, list):
        return ','.join(map(str, value)) or '-'
    if value is None:
        return '未记录'
    return str(value) or '-'


def terminal(after, key):
    if key in ('active', 'phase', 'turn', 'winner', 'over', 'priority', 'chain', 'pending'):
        return after[key]
    pos, _, prop = key.partition('.')
    side = after['sides'][int(pos[0].isupper())]
    pos = pos.lower()
    if re.fullmatch('[ad][123]', pos):
        spot = FIELD[pos[0]] + pos[1]
        unit = next((u for u in side['units'] if u['zone'] == spot), {})
        if not prop:
            return unit.get('id', '-')
        if prop == 'power':
            return f"{unit.get('ap')}/{unit.get('dp')}"
        return unit.get({'max': 'max_dp'}.get(prop, prop))
    value = side[ZONES[pos]]
    if pos == 'marks':
        return value.get(str(int(prop) - 1), 0)
    if prop == 'sort':
        return sorted(value)
    if prop == 'n':
        return len(value)
    if prop in ('first', 'last'):
        return value[0 if prop == 'first' else -1] if value else '-'
    if prop:
        raise KeyError(key)
    return value


def review(raw, commands, expected):
    _, moves, preferences, aim = commands
    name = raw['trial']
    code = name.split('.')[0]
    mismatches = []
    observed = {}
    tests = 0

    def check(label, value, target):
        nonlocal tests
        tests += 1
        if value != target:
            mismatches.append(f'{label} 期望 {target}，实得 {value}')

    check('印号', raw.get('id'), code)
    check('试次目的', raw.get('aim'), aim)
    check('输入设备', raw.get('input'), 'touch')
    check('操作异常', raw.get('issues'), [])
    hits = raw.get('hits', [])
    check('触控命中', bool(hits) and all(len(h) >= 4 and h[3] is True for h in hits), True)
    check('结算完成', raw.get('resolving'), False)
    check('弹窗已关闭', raw.get('windows_open'), False)
    if 'pile_open' in raw:
        check('牌堆已关闭', raw['pile_open'], False)
    after = raw['after']
    check('操作步数', len(raw['moments']), len(moves.split()))
    check('连锁清空', after.get('chain'), 0)
    check('待处理事件清空', after.get('pending'), 0)
    check('已退出优先权窗口', after.get('priority'), -1)
    if 'over=' not in expected[0]:
        check('对局仍在进行', after.get('over'), False)
    if 'active=' not in expected[0]:
        check('行动方', after.get('active'), int('end' in moves.split()))
    if 'phase=' not in expected[0]:
        check('操作阶段', after.get('phase'), 'ACTION')
    menus = raw['menus']
    choices = [m for m in menus if m['kind'] != '优先权']
    effects = [m for m in menus if m['kind'] == '效果']
    picked = [m['pick'] for m in choices]
    options = [t for m in effects for t in m['options']]
    for i, m in enumerate(menus):
        check(f'菜单{i+1}选项有效', m['pick'] in m['options'], True)
    index = 0
    for token in preferences.split('@', 1)[0].split('>'):
        if not token:
            continue
        selected = next((i for i in range(index, len(picked)) if token in picked[i]), None)
        check('依次点选 ' + token, selected is not None, True)
        if selected is not None:
            index = selected + 1
    for field in expected[0].split():
        key, target = field.split('=', 1)
        target = target.replace('*', code)
        if key.endswith('.sort') and target != '-':
            target = ','.join(sorted(target.split(',')))
        observed[key] = describe(terminal(after, key))
        check(key, observed[key], target)
    for field in expected[1].split():
        key, target = field.split('=', 1)
        if key in ('has', 'absent'):
            check('效果选项含 ' + target, any(target in o for o in options), key == 'has')
        elif key == 'count':
            check('效果选择次数', len(effects), int(target))
        elif key == 'depth':
            check('连锁深度', max([m['chain'] for m in menus] + [0]), int(target))
        elif key == 'step':
            check('触控步骤含 ' + target, any(target in t for t in raw['steps']), True)
        elif key == 'log':
            check('操作记录含 ' + target, target in raw['log'], True)
        else:
            raise KeyError(field)
    return dict(trial=name, passed=not mismatches, checks=tests, failures=mismatches,
                actual=observed, choices=picked, driver=raw.get('driver'), hits=len(hits))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('records', type=Path, nargs='+', help='单次完整运行目录或多个分片目录')
    parser.add_argument('--output', type=Path, help='保存逐案核验结果的 JSON 文件')
    parser.add_argument('--only', default='', help='仅核对选定印号或试次前缀，多项用逗号分隔')
    args = parser.parse_args()
    scenarios = rows('scenarios.psv', 4)
    expected = rows('ui_expect.psv', 2)
    if scenarios.keys() != expected.keys():
        raise ValueError(f'缺少试次或判据 {scenarios.keys() ^ expected.keys()}')
    required = [k for k in scenarios if k.startswith(tuple(args.only.split(',')))]
    if not required:
        parser.error('没有匹配的试次')
    files = {}
    for base in args.records:
        for path in base.rglob('ui-M[23]-*.json'):
            name = path.stem.removeprefix('ui-')
            if name not in required:
                continue
            if name in files:
                raise ValueError(f'{name} 有多份记录，请选择单次运行')
            files[name] = path
    results = []
    for name in required:
        if name not in files:
            result = dict(trial=name, passed=False, checks=0, failures=['缺少实际操作记录'])
        else:
            raw = json.loads(files[name].read_text(encoding='utf-8'))
            if name != raw.get('trial'):
                raise ValueError('试次与文件名不一致 ' + name)
            result = review(raw, scenarios[name], expected[name])
        results.append(result)
        if not result['passed']:
            print(name, '，'.join(result['failures']))
    failures = sum(1 for r in results if not r['passed'])
    tests = sum(r['checks'] for r in results)
    print(f'实际记录 {len(files)}/{len(required)}，核对 {tests} 项，异常或缺失 {failures} 场')
    if args.output:
        args.output.write_text(json.dumps(results, ensure_ascii=False, indent=2)+'\n', encoding='utf-8')
    return int(bool(failures))


if __name__ == '__main__':
    raise SystemExit(main())
