# -*- coding: utf-8 -*-
"""
东方文旅 - 美食站 AI 每周自动更新脚本（仿扣子智能体）
生成一个新省份的 3 道菜 → 写入 7 个 JSON + SVG 图 → watcher 自动部署上线
用法: python gen_dish_weekly.py [省份名]   （默认自动选下一个省份）
"""
import json, os, sys, re, io, datetime, random, shutil
sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding='utf-8', errors='replace')

DS_KEY = 'sk-97c66f8c44bb47bb8a30a0910adb1033'
DATA = r'E:\网站源码\网站源码\中国美食\data'
IMG = r'E:\网站源码\网站源码\中国美食\images'
BACKUP = r'E:\网站源码\网站源码\中国美食\backup'

# 34 省（+直辖市）中文名/英文名，按序轮转
PROVINCES = [
    ("zhejiang", "浙江", "Zhejiang"), ("jiangsu", "江苏", "Jiangsu"), ("shandong", "山东", "Shandong"),
    ("fujian", "福建", "Fujian"), ("hunan", "湖南", "Hunan"), ("anhui", "安徽", "Anhui"),
    ("henan", "河南", "Henan"), ("hubei", "湖北", "Hubei"), ("jiangxi", "江西", "Jiangxi"),
    ("guangxi", "广西", "Guangxi"), ("hainan", "海南", "Hainan"), ("guizhou", "贵州", "Guizhou"),
    ("yunnan", "云南", "Yunnan"), ("shaanxi", "陕西", "Shaanxi"), ("gansu", "甘肃", "Gansu"),
    ("qinhuang", "青海", "Qinghai"), ("ningxia", "宁夏", "Ningxia"), ("xinjiang", "新疆", "Xinjiang"),
    ("xizang", "西藏", "Tibet"), ("neimenggu", "内蒙古", "Inner Mongolia"), ("heilongjiang", "黑龙江", "Heilongjiang"),
    ("jilin", "吉林", "Jilin"), ("liaoning", "辽宁", "Liaoning"), ("shanxi", "山西", "Shanxi"),
    ("hebei", "河北", "Hebei"), ("beijing", "北京", "Beijing"), ("tianjin", "天津", "Tianjin"),
    ("shanghai", "上海", "Shanghai"), ("chongqing", "重庆", "Chongqing"), ("guangdong", "广东", "Guangdong"),
]

def ds_chat(prompt, max_tokens=2500):
    """调 DeepSeek，返回文本"""
    import urllib.request
    body = json.dumps({
        "model": "deepseek-chat",
        "messages": [{"role": "user", "content": prompt}],
        "temperature": 1.0, "max_tokens": max_tokens,
    }).encode()
    req = urllib.request.Request('https://api.deepseek.com/chat/completions', data=body, method='POST')
    req.add_header('Content-Type', 'application/json')
    req.add_header('Authorization', 'Bearer ' + DS_KEY)
    with urllib.request.urlopen(req, timeout=120) as r:
        j = json.loads(r.read().decode())
    return j['choices'][0]['message']['content'].strip()

def parse_json(text):
    """从 LLM 输出提取 JSON（数组或对象，去 markdown 代码块）"""
    text = text.strip()
    if text.startswith('```'):
        text = re.sub(r'^```\w*\n?', '', text)
        text = re.sub(r'\n?```$', '', text)
    text = text.strip()
    # 直接解析
    try:
        return json.loads(text)
    except Exception:
        pass
    # 数组 [..]
    s, e = text.find('['), text.rfind(']')
    if s >= 0 and e > s:
        try:
            return json.loads(text[s:e+1])
        except Exception:
            pass
    # 对象 {..}
    s, e = text.find('{'), text.rfind('}')
    if s >= 0 and e > s:
        return json.loads(text[s:e+1])
    raise ValueError('无法解析 LLM JSON 输出: ' + text[:100])

def gen_dishes(province_zh, city):
    """AI 生成该省 3 道菜（中文完整字段）"""
    prompt = f'''你是一位中华美食文化专家。请为"{province_zh}·{city}"选择 3 道最具代表性的菜，输出 JSON 数组（不要 markdown 代码块），每道菜字段：
{{
  "name": "菜名",
  "tags": ["2-3个中文标签"],
  "description": "60字左右的菜色与口感描述",
  "history": "60字历史渊源",
  "method": "制作方法，用<br>分行，5-6步",
  "eatingGuide": "怎么吃最好，60字，以<b>金句</b>开头",
  "culturalCode": "文化内涵，60字，以<b>金句</b>开头",
  "honestTalk": "一句大实话，60字"
}}
要求：菜名要有代表性、避免重复已有名菜、内容专业、语言生动口语化。'''
    return parse_json(ds_chat(prompt))

def gen_en(dishes, province_en):
    """AI 生成英文版（同 3 道菜）"""
    prompt = f'''Translate this Chinese food data for {province_en} province into English. Output JSON array (no markdown). Each dish: {{
  "name": "English name",
  "tags": ["2-3 tags"],
  "description": "50-word description",
  "history": "50-word history",
  "method": "steps separated by <br>, 5-6 steps",
  "eatingGuide": "50 words, start with <b>key phrase</b>",
  "culturalCode": "50 words, start with <b>key phrase</b>",
  "honestTalk": "50 words"
}}
Chinese data: {json.dumps(dishes, ensure_ascii=False)}'''
    return parse_json(ds_chat(prompt))

def gen_svg(name, region):
    """生成菜名 SVG 图（简单美观）"""
    colors = ['#e74c3c', '#e67e22', '#f39c12', '#27ae60', '#2980b9', '#8e44ad']
    c = random.choice(colors)
    svg = f'''<svg xmlns="http://www.w3.org/2000/svg" width="600" height="400" viewBox="0 0 600 400">
<rect width="600" height="400" fill="#fdf6ec"/>
<circle cx="300" cy="200" r="130" fill="{c}" opacity="0.15"/>
<circle cx="300" cy="200" r="90" fill="{c}" opacity="0.25"/>
<text x="300" y="190" font-family="'Microsoft YaHei','SimHei',sans-serif" font-size="52" fill="#2c3e50" text-anchor="middle" font-weight="bold">{name}</text>
<text x="300" y="240" font-family="'Microsoft YaHei','SimHei',sans-serif" font-size="24" fill="{c}" text-anchor="middle">{region}</text>
<text x="300" y="330" font-family="Arial,sans-serif" font-size="16" fill="#95a5a6" text-anchor="middle">ChinaFood • 中华美食</text>
</svg>'''
    return svg

def safe_write(path, obj):
    """备份 + 写 JSON（验证有效性）"""
    if os.path.exists(path):
        shutil.copy2(path, os.path.join(BACKUP, os.path.basename(path) + '.bak'))
    data = json.dumps(obj, ensure_ascii=False, indent=1)
    json.loads(data)  # 验证
    open(path, 'w', encoding='utf-8', newline='\n').write(data)

def main():
    today = datetime.date.today()
    date_zh = f"{today.year}年{today.month}月{today.day}日"
    # 选省份：从 index.json 已 live 的省份之后轮转
    idx = json.loads(open(os.path.join(DATA, 'index.json'), encoding='utf-8').read())
    live = {p['id'] for p in idx['provinces'] if p.get('status') == 'live'}
    nxt = None
    for pid, zh, en in PROVINCES:
        if pid not in live:
            nxt = (pid, zh, en)
            break
    if nxt is None:
        nxt = random.choice(PROVINCES)
    pid, province_zh, province_en = nxt
    city = {'zhejiang': '杭州', 'jiangsu': '南京', 'shandong': '济南', 'fujian': '福州', 'hunan': '长沙',
            'anhui': '合肥', 'henan': '郑州', 'hubei': '武汉', 'jiangxi': '南昌', 'guangxi': '南宁',
            'hainan': '海口', 'guizhou': '贵阳', 'yunnan': '昆明', 'shaanxi': '西安', 'gansu': '兰州',
            'qinhuang': '西宁', 'ningxia': '银川', 'xinjiang': '乌鲁木齐', 'xizang': '拉萨', 'neimenggu': '呼和浩特',
            'heilongjiang': '哈尔滨', 'jilin': '长春', 'liaoning': '沈阳', 'shanxi': '太原', 'hebei': '石家庄',
            'beijing': '北京', 'tianjin': '天津', 'shanghai': '上海', 'chongqing': '重庆', 'guangdong': '广州'}.get(pid, province_zh)
    print(f'本周省份: {province_zh}·{city} ({province_en})')

    # 1. 生成中文 3 道菜
    dishes = gen_dishes(province_zh, city)
    print(f'AI 生成 {len(dishes)} 道菜: {[d["name"] for d in dishes]}')
    # 2. 生成英文
    try:
        dishes_en = gen_en(dishes, province_en)
    except Exception as e:
        print(f'英文生成失败({str(e)[:50]})，用中文填充')
        dishes_en = dishes

    # 3. 写 updates-zh.json（新条目）
    up = json.loads(open(os.path.join(DATA, 'updates-zh.json'), encoding='utf-8').read())
    nid = f"{pid}-{len(up)+1:03d}"
    up.insert(0, {"id": nid, "date": date_zh, "region": f"{province_zh}·{city}", "dishes": dishes})
    safe_write(os.path.join(DATA, 'updates-zh.json'), up)

    # 4. 写 updates-en.json
    upe = json.loads(open(os.path.join(DATA, 'updates-en.json'), encoding='utf-8').read())
    upe.insert(0, {"id": nid, "date": f"{today.year}-{today.month:02d}-{today.day:02d}", "region": f"{province_en} · {city}", "dishes": dishes_en})
    safe_write(os.path.join(DATA, 'updates-en.json'), upe)

    # 5. 写 index-zh.json（加每道菜简化条目）+ SVG 图
    iz = json.loads(open(os.path.join(DATA, 'index-zh.json'), encoding='utf-8').read())
    for i, d in enumerate(dishes):
        img = f"images/gen-{pid}-{i+1}.svg"
        iz.insert(0, {"name": d["name"], "image": img, "tags": d.get("tags", []), "description": d.get("description", ""), "region": f"{province_zh}·{city}", "date": date_zh})
        open(os.path.join(IMG, f"gen-{pid}-{i+1}.svg"), 'w', encoding='utf-8', newline='\n').write(gen_svg(d["name"], f"{province_zh}·{city}"))
    safe_write(os.path.join(DATA, 'index-zh.json'), iz)

    # 6. 写 index-en.json
    ie = json.loads(open(os.path.join(DATA, 'index-en.json'), encoding='utf-8').read())
    for i, d in enumerate(dishes_en):
        ie.insert(0, {"name": d.get("name", dishes[i]["name"]), "image": f"images/gen-{pid}-{i+1}.svg", "tags": d.get("tags", []), "description": d.get("description", ""), "region": f"{province_en} · {city}", "date": f"{today.year}-{today.month:02d}-{today.day:02d}"})
    safe_write(os.path.join(DATA, 'index-en.json'), ie)

    # 7. 写 preview-zh.json（新省份 coming 预告）
    pz = json.loads(open(os.path.join(DATA, 'preview-zh.json'), encoding='utf-8').read())
    if not any(x.get('id') == pid for x in pz):
        pz.insert(0, {"id": pid, "province": f"{province_zh}省", "status": "coming", "dishes": [{"name": d["name"], "desc": d.get("description", "")[:40]} for d in dishes]})
    safe_write(os.path.join(DATA, 'preview-zh.json'), pz)

    # 8. 写 preview-en.json
    pe = json.loads(open(os.path.join(DATA, 'preview-en.json'), encoding='utf-8').read())
    if not any(x.get('id') == pid for x in pe):
        pe.insert(0, {"id": pid, "province": province_en, "status": "coming", "dishes": [{"name": d.get("name", ""), "desc": d.get("description", "")[:40]} for d in dishes_en]})
    safe_write(os.path.join(DATA, 'preview-en.json'), pe)

    # 9. 更新 index.json（省份总览）
    if not any(p.get('id') == pid for p in idx['provinces']):
        idx['provinces'].append({"id": pid, "name_en": province_en, "name_zh": f"{province_zh}省", "dish_count": len(dishes), "status": "live"})
    else:
        for p in idx['provinces']:
            if p.get('id') == pid:
                p['dish_count'] = p.get('dish_count', 0) + len(dishes)
                p['status'] = 'live'
    safe_write(os.path.join(DATA, 'index.json'), idx)

    print(f'✅ 全部写入完成（{len(dishes)} 道菜 → 7 个 JSON + {len(dishes)} 个 SVG）')
    print(f'   updates-zh 条目: {len(up)} | index-zh 菜: {len(iz)} | index.json 省份: {len(idx["provinces"])}')
    print(f'   watcher 检测到变化后自动部署上线')

if __name__ == '__main__':
    main()
