"""
Generates the simulated dataset for the Retail Sales & Inventory SQL project.

The data is synthetic but built on patterns from running convenience stores in Cairo:
popular items drive most revenue, cold drinks and ice cream peak in summer,
shopping moves to the evening in Ramadan, prices rise with inflation,
one supplier is often late, and some products stop selling but stay on the shelf.

Run:  python generate_data.py      -> writes ../sql/02_data.sql
The random seed is fixed, so the output is the same on every run.
"""
import random
from datetime import date, datetime, timedelta
from pathlib import Path

random.seed(42)
START, END = date(2025, 1, 1), date(2026, 11, 30)
OUT = Path(__file__).resolve().parent.parent / "sql" / "02_data.sql"

stores = [
    (1, "Maadi", "Maadi", date(2019, 9, 1)),
    (2, "Nasr City", "Nasr City", date(2021, 3, 1)),
    (3, "New Cairo", "Fifth Settlement", date(2025, 6, 1)),
]
store_base = {1: 34, 2: 28, 3: 22}            # receipts per day at full speed

categories = ["Beverages", "Snacks", "Dairy", "Bakery", "Confectionery",
              "Frozen", "Personal Care", "Household"]

# supplier_id, name, promised lead days, typical extra delay (days), chance of short delivery
suppliers = [
    (1, "Nile Beverages Co.", 3, 0, 0.02),
    (2, "Delta Foods", 4, 1, 0.04),
    (3, "Cairo Dairy Farms", 2, 0, 0.03),
    (4, "Golden Bakery Supply", 1, 0, 0.02),
    (5, "Sweet Line Trading", 5, 4, 0.12),       # the unreliable one
    (6, "Polar Frozen Foods", 4, 2, 0.06),
    (7, "CleanCare Distribution", 6, 1, 0.03),
    (8, "HomePlus Wholesale", 5, 0, 0.02),
]
cat_supplier = {1: 1, 2: 2, 3: 3, 4: 4, 5: 5, 6: 6, 7: 7, 8: 8}

items = {
    "Beverages": [("Cola 330ml can", 9, 14), ("Cola 1L", 18, 26), ("Orange Soda 330ml", 8.5, 13),
                  ("Mineral Water 600ml", 4, 7), ("Mineral Water 1.5L", 7, 11), ("Apple Juice 1L", 28, 40),
                  ("Mango Juice 1L", 29, 42), ("Iced Tea 500ml", 13, 20), ("Energy Drink 250ml", 22, 33),
                  ("Sparkling Water 330ml", 10, 16), ("Guava Juice 235ml", 6, 10), ("Malt Drink 330ml", 11, 17),
                  ("Sports Drink 500ml", 15, 23), ("Cold Coffee 240ml", 20, 30), ("Lemon Mint 1L", 24, 35)],
    "Snacks": [("Potato Chips Salted 45g", 6, 10), ("Potato Chips Cheese 45g", 6, 10), ("Corn Puffs 30g", 3, 5),
               ("Salted Peanuts 100g", 14, 22), ("Mixed Nuts 150g", 55, 80), ("Pretzels 80g", 12, 18),
               ("Popcorn Butter 70g", 11, 17), ("Rice Crackers 60g", 13, 20), ("Tortilla Chips 150g", 25, 38),
               ("Sunflower Seeds 100g", 9, 15), ("Biscuit Sticks 40g", 5, 8), ("Crackers 6-pack", 16, 24),
               ("Granola Bar", 12, 19), ("Dried Dates 250g", 30, 45), ("Protein Bar", 35, 52)],
    "Dairy": [("Full Cream Milk 1L", 32, 42), ("Skimmed Milk 1L", 33, 44), ("Plain Yogurt 105g", 5, 8),
              ("Strawberry Yogurt 105g", 6, 9), ("White Cheese 500g", 45, 62), ("Processed Cheese 8 portions", 28, 40),
              ("Butter 200g", 55, 75), ("Labneh 250g", 26, 37), ("Cream 200ml", 22, 31), ("Chocolate Milk 200ml", 9, 14),
              ("Feta Cheese 250g", 38, 54), ("Rumi Cheese 250g", 70, 95), ("Rice Pudding Cup", 10, 15),
              ("Drinking Yogurt 250ml", 12, 18), ("Eggs 10-pack", 55, 70)],
    "Bakery": [("Baladi Bread 5 pcs", 5, 8), ("Toast Bread White", 20, 28), ("Toast Bread Brown", 23, 32),
               ("Croissant Plain", 8, 13), ("Croissant Chocolate", 10, 16), ("Burger Buns 4 pcs", 14, 21),
               ("Pita Bread 6 pcs", 9, 14), ("Rusk 200g", 15, 23), ("Muffin Vanilla", 9, 14),
               ("Cake Slice Chocolate", 11, 17), ("Feteer Small", 18, 27), ("Bread Sticks 150g", 12, 18),
               ("Ka'ak 250g", 25, 38), ("Swiss Roll", 7, 11), ("Date Cookies 300g", 30, 45)],
    "Confectionery": [("Milk Chocolate Bar 35g", 11, 17), ("Dark Chocolate 100g", 38, 55), ("Wafer Bar", 5, 8),
                      ("Caramel Bar 50g", 14, 21), ("Chewing Gum Mint", 4, 7), ("Gummy Bears 80g", 15, 23),
                      ("Lollipop", 2, 4), ("Hazelnut Spread 350g", 85, 120), ("Toffee 200g", 28, 42),
                      ("Halawa 250g", 32, 46), ("Cocoa Biscuits", 6, 9), ("Marshmallow 150g", 20, 30),
                      ("Mint Candy Roll", 6, 10), ("Chocolate Box 150g", 75, 110), ("Jelly Cup", 5, 8)],
    "Frozen": [("Ice Cream Cone Vanilla", 12, 19), ("Ice Cream Stick Chocolate", 9, 15), ("Ice Cream Tub 1L", 60, 88),
               ("Frozen Peas 400g", 22, 32), ("Frozen Mixed Veg 400g", 24, 35), ("Frozen Chicken Nuggets 400g", 85, 120),
               ("Frozen Pizza Margherita", 70, 100), ("Frozen French Fries 1kg", 55, 78), ("Frozen Burgers 4 pcs", 75, 105),
               ("Ice Cubes 2kg", 10, 16), ("Frozen Okra 400g", 26, 37), ("Frozen Molokhia 400g", 20, 30),
               ("Popsicle Mango", 6, 10), ("Frozen Spring Rolls", 45, 65), ("Frozen Kofta 500g", 95, 135)],
    "Personal Care": [("Shampoo 400ml", 65, 92), ("Toothpaste 100ml", 30, 44), ("Toothbrush Medium", 18, 28),
                      ("Bath Soap 125g", 12, 18), ("Hand Wash 500ml", 35, 50), ("Deodorant Spray", 70, 99),
                      ("Shaving Foam", 55, 78), ("Wet Wipes 72 pcs", 28, 40), ("Tissues Pocket Pack", 4, 7),
                      ("Hand Sanitizer 100ml", 20, 30), ("Lip Balm", 25, 38), ("Cotton Buds", 15, 22),
                      ("Body Lotion 250ml", 60, 85), ("Razor 3-pack", 40, 58), ("Sunscreen 50ml", 120, 170)],
    "Household": [("Dish Soap 750ml", 30, 42), ("Laundry Powder 1kg", 60, 82), ("Bleach 1L", 18, 26),
                  ("Kitchen Towels 2 rolls", 32, 45), ("Toilet Paper 6 rolls", 45, 62), ("Garbage Bags 30 pcs", 25, 36),
                  ("Aluminium Foil 10m", 35, 50), ("Cling Film 30m", 30, 43), ("Floor Cleaner 1L", 38, 54),
                  ("Sponges 3-pack", 12, 18), ("Air Freshener", 55, 78), ("Matches 10 boxes", 8, 13),
                  ("Light Bulb LED", 45, 65), ("AA Batteries 4-pack", 40, 58), ("Insect Spray", 70, 98)],
}

products = []
pid = 0
for cid, cat in enumerate(categories, start=1):
    for name, cost, price in items[cat]:
        pid += 1
        products.append({"id": pid, "name": name, "cat": cid, "sup": cat_supplier[cid],
                         "cost": float(cost), "price": float(price)})

# Popularity: a few products sell a lot, many sell a little (Pareto-like)
order = list(range(len(products)))
random.shuffle(order)
for rank, idx in enumerate(order, start=1):
    products[idx]["pop"] = 1.0 / (rank ** 0.85)
# Staples are always popular
for p in products:
    if p["name"] in ("Mineral Water 600ml", "Baladi Bread 5 pcs", "Full Cream Milk 1L", "Cola 330ml can",
                     "Potato Chips Salted 45g", "Plain Yogurt 105g", "Toilet Paper 6 rolls", "Eggs 10-pack"):
        p["pop"] = max(p["pop"], 0.9)

# Products whose demand dies in mid-2026 (the dead stock the analysis should find)
dead = random.sample([p for p in products if p["pop"] < 0.05], 7)
for p in dead:
    p["dies_on"] = date(2026, random.randint(5, 7), random.randint(1, 28))

for p in products:
    weekly = p["pop"] * 140
    p["reorder"] = max(5, int(round(weekly * 0.6 / 5) * 5))

ramadan = [(date(2025, 3, 1), date(2025, 3, 29)), (date(2026, 2, 18), date(2026, 3, 19))]
PRICE_RISE = date(2026, 3, 1)          # one general price increase (inflation)
RISE = 1.15


def in_ramadan(d):
    return any(a <= d <= b for a, b in ramadan)


def season_factor(cat, d):
    m = d.month
    if cat in ("Beverages", "Frozen"):
        return {6: 1.45, 7: 1.6, 8: 1.55, 5: 1.2, 9: 1.2, 12: 0.8, 1: 0.75, 2: 0.8}.get(m, 1.0)
    if cat == "Confectionery":
        return 1.2 if m in (12, 1) else 1.0
    return 1.0


def ramadan_factor(p, d):
    if not in_ramadan(d):
        return 1.0
    if p["name"] in ("Dried Dates 250g", "Date Cookies 300g", "Ka'ak 250g", "Lemon Mint 1L", "Guava Juice 235ml",
                     "Feteer Small", "Halawa 250g", "Rice Pudding Cup", "Frozen Spring Rolls", "Frozen Molokhia 400g"):
        return 3.5
    if p["cat"] in (1, 4):
        return 1.3
    return 0.95


def hour_weights(d):
    if in_ramadan(d):
        w = {h: 0.3 for h in range(8, 24)}
        w.update({17: 1.5, 18: 2.2, 21: 2.5, 22: 3.0, 23: 2.8, 0: 2.2, 1: 1.4})
    else:
        w = {h: 1.0 for h in range(8, 24)}
        w.update({8: 0.8, 9: 1.1, 13: 1.6, 14: 1.7, 15: 1.4, 19: 1.9, 20: 2.2, 21: 2.1, 22: 1.6, 23: 0.9, 0: 0.4})
    return list(w.keys()), list(w.values())


dow_factor = {0: 0.92, 1: 0.9, 2: 0.95, 3: 1.25, 4: 1.3, 5: 1.0, 6: 0.95}  # Mon..Sun, Thu/Fri busiest

sales, sale_items = [], []
units_sold = {}            # (store, product, date) -> qty, for purchase orders
sale_id = 0
d = START
while d <= END:
    months = (d.year - START.year) * 12 + d.month - 1
    trend = 1 + 0.012 * months
    for sid, _, _, opened in stores:
        if d < opened:
            continue
        ramp = 1.0
        if sid == 3:
            age = (d - opened).days
            ramp = min(1.0, 0.35 + age / 240)
        lam = store_base[sid] * trend * ramp * dow_factor[d.weekday()] * (1.1 if in_ramadan(d) else 1.0)
        n = max(0, int(random.gauss(lam, lam ** 0.5)))
        hours, hw = hour_weights(d)
        pw = []
        for p in products:
            if p.get("dies_on") and d >= p["dies_on"]:
                pw.append(0.0)
                continue
            cat = categories[p["cat"] - 1]
            pw.append(p["pop"] * season_factor(cat, d) * ramadan_factor(p, d))
        for _ in range(n):
            sale_id += 1
            h = random.choices(hours, hw)[0]
            day = d + timedelta(days=1) if h in (0, 1) else d
            ts = datetime(day.year, day.month, day.day, h, random.randint(0, 59), random.randint(0, 59))
            if ts.date() > END:
                ts = datetime(d.year, d.month, d.day, 23, random.randint(0, 59), random.randint(0, 59))
            share_wallet = 0.05 + 0.25 * months / 23
            pay = random.choices(["Cash", "Card", "Wallet"], [0.65 - share_wallet * 0.6, 0.35 - share_wallet * 0.4, share_wallet])[0]
            sales.append((sale_id, sid, ts.strftime("%Y-%m-%d %H:%M:%S"), pay))
            k = min(len(products), max(1, int(random.expovariate(1 / 2.4)) + 1))
            chosen = set()
            while len(chosen) < k:
                chosen.add(random.choices(range(len(products)), pw)[0])
            # Cola and chips are often bought together
            if 0 in chosen and random.random() < 0.45:
                chosen.add(15)
            for idx in chosen:
                p = products[idx]
                qty = 1 if random.random() < 0.7 else random.randint(2, 4)
                base = p["price"] if d < PRICE_RISE else round(p["price"] * RISE)
                price = round(base * 0.9, 2) if random.random() < 0.05 else base
                sale_items.append((sale_id, p["id"], qty, price))
                key = (sid, p["id"])
                units_sold.setdefault(key, {}).setdefault(d, 0)
                units_sold[key][d] += qty
    d += timedelta(days=1)

# Purchase orders: each store reorders each product about every 7-14 days,
# sized to cover recent demand. Delivery delay depends on the supplier.
sup_by_id = {s[0]: s for s in suppliers}
pos, po_id = [], 0
for (sid, prod_id), daily in units_sold.items():
    p = products[prod_id - 1]
    _, _, lead, extra, short_p = sup_by_id[p["sup"]]
    opened = stores[sid - 1][3]
    day = max(START, opened) + timedelta(days=random.randint(0, 6))
    while day <= END:
        window = [daily.get(day - timedelta(days=i), 0) for i in range(1, 15)]
        demand = sum(window)
        cycle = random.randint(7, 14)
        if demand > 0 or day.month == 1:
            po_id += 1
            qty = max(6, int(demand * cycle / 14 * 1.2 / 6 + 1) * 6)
            delay = max(0, int(random.gauss(extra, 1.2 if extra else 0.6)))
            if extra >= 4 and random.random() < 0.25:
                delay += random.randint(3, 7)
            received = day + timedelta(days=lead + delay)
            if received > END:
                rec, qrec = None, None
            else:
                rec = received
                qrec = qty if random.random() > short_p else int(qty * random.uniform(0.5, 0.9))
            pos.append((po_id, sid, prod_id, p["sup"], day, rec, qty, qrec))
        day += timedelta(days=cycle)

# Stock on hand at 2026-11-30
inventory = []
last30 = [END - timedelta(days=i) for i in range(30)]
for sid, *_ in stores:
    for p in products:
        daily = units_sold.get((sid, p["id"]), {})
        avg = sum(daily.get(x, 0) for x in last30) / 30
        if p.get("dies_on"):
            qty = random.randint(18, 60)                      # left on the shelf
        elif random.random() < 0.08 and avg > 1:
            qty = random.randint(0, max(1, int(avg * 2)))     # running low
        else:
            qty = int(avg * random.uniform(6, 20)) + random.randint(0, 8)
        inventory.append((sid, p["id"], qty))


def q(v):
    if v is None:
        return "NULL"
    if isinstance(v, (int, float)):
        return str(v)
    if isinstance(v, (date, datetime)):
        return f"'{v.isoformat()}'"
    return "'" + str(v).replace("'", "''") + "'"


def inserts(f, table, cols, rows, batch=1000):
    for i in range(0, len(rows), batch):
        chunk = rows[i:i + batch]
        f.write(f"INSERT INTO {table} ({', '.join(cols)}) VALUES\n")
        f.write(",\n".join("(" + ", ".join(q(v) for v in r) + ")" for r in chunk))
        f.write(";\n")


with OUT.open("w", encoding="utf-8", newline="\n") as f:
    f.write("-- Simulated data generated by data/generate_data.py (seed 42). Do not edit by hand.\n")
    f.write("USE retail_store;\nSET autocommit = 0;\n\n")
    inserts(f, "stores", ["store_id", "store_name", "district", "opened_on"], stores)
    inserts(f, "categories", ["category_id", "category_name"], list(enumerate(categories, start=1)))
    inserts(f, "suppliers", ["supplier_id", "supplier_name", "promised_lead_days"], [s[:3] for s in suppliers])
    inserts(f, "products", ["product_id", "product_name", "category_id", "supplier_id", "unit_cost", "unit_price", "reorder_level"],
            [(p["id"], p["name"], p["cat"], p["sup"], round(p["cost"] * RISE, 2), float(round(p["price"] * RISE)), p["reorder"])
             for p in products])
    inserts(f, "sales", ["sale_id", "store_id", "sold_at", "payment_type"], sales)
    inserts(f, "sale_items", ["sale_id", "product_id", "quantity", "unit_price"], sale_items)
    inserts(f, "purchase_orders", ["po_id", "store_id", "product_id", "supplier_id", "ordered_on", "received_on",
                                   "qty_ordered", "qty_received"], pos)
    inserts(f, "inventory", ["store_id", "product_id", "qty_on_hand"], inventory)
    f.write("\nCOMMIT;\n")

print(f"products={len(products)} sales={len(sales)} sale_items={len(sale_items)} "
      f"purchase_orders={len(pos)} inventory={len(inventory)} -> {OUT}")
