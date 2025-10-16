import pandas as pd
import numpy as np
from faker import Faker
import uuid
import json
from datetime import datetime, timedelta
import random
import os

# Set seed for reproducibility
np.random.seed(42)
random.seed(42)
fake = Faker()
Faker.seed(42)

# Create output directory
os.makedirs('bronze_data', exist_ok=True)

print("🍗 Generating KFC Bronze Layer Mock Data...")
print("=" * 60)

# ============================================================================
# PRODUCTS AND COMBOS DEFINITION
# ============================================================================

# Product catalog - Zinger Burger will be the star performer
products_data = [
    {'product_id': 'prd-001', 'name': 'Zinger Burger', 'price': 9.95},
    {'product_id': 'prd-002', 'name': 'Original Recipe Burger', 'price': 8.95},
    {'product_id': 'prd-003', 'name': 'Spicy Chicken Burger', 'price': 9.50},
    {'product_id': 'prd-004', 'name': '3pc Chicken', 'price': 8.50},
    {'product_id': 'prd-005', 'name': '6pc Bucket', 'price': 15.95},
    {'product_id': 'prd-006', 'name': '9pc Bucket', 'price': 22.95},
    {'product_id': 'prd-007', 'name': 'Hot Wings', 'price': 7.95},
    {'product_id': 'prd-008', 'name': 'Popcorn Chicken', 'price': 6.95},
    {'product_id': 'prd-009', 'name': 'Regular Fries', 'price': 3.95},
    {'product_id': 'prd-010', 'name': 'Large Fries', 'price': 4.95},
    {'product_id': 'prd-011', 'name': 'Coleslaw', 'price': 3.50},
    {'product_id': 'prd-012', 'name': 'Mashed Potato', 'price': 3.50},
    {'product_id': 'prd-013', 'name': 'Corn', 'price': 3.50},
    {'product_id': 'prd-014', 'name': 'Pepsi', 'price': 3.00},
    {'product_id': 'prd-015', 'name': 'Sprite', 'price': 3.00},
    {'product_id': 'prd-016', 'name': 'Water', 'price': 2.50},
]

combos_data = [
    {
        'combo_id': 'cmb-001',
        'combo_name': 'Zinger Combo',
        'combo_price': 13.95,
        'combo_items': [{'product_id': 'prd-001', 'quantity': 1}, {'product_id': 'prd-009', 'quantity': 1}, {'product_id': 'prd-014', 'quantity': 1}]
    },
    {
        'combo_id': 'cmb-002',
        'combo_name': 'Family Feast',
        'combo_price': 32.95,
        'combo_items': [{'product_id': 'prd-006', 'quantity': 1}, {'product_id': 'prd-010', 'quantity': 2}, {'product_id': 'prd-011', 'quantity': 1}]
    },
    {
        'combo_id': 'cmb-003',
        'combo_name': 'Chicken Feast Combo',
        'combo_price': 18.99,
        'combo_items': [{'product_id': 'prd-004', 'quantity': 1}, {'product_id': 'prd-009', 'quantity': 1}, {'product_id': 'prd-014', 'quantity': 1}]
    },
    {
        'combo_id': 'cmb-004',
        'combo_name': 'Hot Wings Meal',
        'combo_price': 11.95,
        'combo_items': [{'product_id': 'prd-007', 'quantity': 1}, {'product_id': 'prd-009', 'quantity': 1}, {'product_id': 'prd-015', 'quantity': 1}]
    },
    {
        'combo_id': 'cmb-005',
        'combo_name': 'Popcorn Box',
        'combo_price': 10.50,
        'combo_items': [{'product_id': 'prd-008', 'quantity': 1}, {'product_id': 'prd-009', 'quantity': 1}, {'product_id': 'prd-016', 'quantity': 1}]
    },
]

# Save product and combo data
df_products = pd.DataFrame(products_data)
df_combos = pd.DataFrame(combos_data)
df_combos['combo_items'] = df_combos['combo_items'].apply(json.dumps)

df_products.to_csv('bronze_data/KFC_PRODUCT.csv', index=False)
df_combos.to_csv('bronze_data/KFC_COMBO.csv', index=False)

print(f"✅ Generated KFC_PRODUCT.csv ({len(df_products)} products)")
print(f"✅ Generated KFC_COMBO.csv ({len(df_combos)} combos)")

# ============================================================================
# CUSTOMER GENERATION WITH OVERLAP
# ============================================================================

def apply_data_quality_issues(name, email, phone):
    """Apply SQL-friendly data quality issues"""
    
    # Name variations: extra spaces, case issues
    name_variations = [
        name,  # normal
        f" {name} ",  # extra spaces
        name.lower(),  # lowercase
        name.upper(),  # uppercase
    ]
    name = random.choice(name_variations)
    
    # Email variations: case issues, spaces
    if email and random.random() > 0.05:  # 5% null emails
        email_variations = [
            email,
            email.upper(),
            f" {email}",
            email.replace('@', '@').upper()[:5] + email[5:],  # mixed case
        ]
        email = random.choice(email_variations)
    else:
        email = None
    
    # Phone number format variations
    if phone:
        # Base: +61400123456
        clean_phone = phone.replace('+61', '').replace(' ', '').replace('-', '')
        phone_variations = [
            f"+61 {clean_phone[:3]} {clean_phone[3:6]} {clean_phone[6:]}",  # +61 400 123 456
            f"+61-{clean_phone[:3]}-{clean_phone[3:6]}-{clean_phone[6:]}",  # +61-400-123-456
            f"0{clean_phone}",  # 0400123456
            f"+61{clean_phone}",  # +61400123456
        ]
        phone = random.choice(phone_variations)
    
    return name, email, phone

# Generate base customer pool (500 unique individuals)
base_customers = []
for i in range(500):
    base_name = fake.name()
    base_email = fake.email()
    base_phone = f"+614{random.randint(10000000, 99999999)}"
    base_birthday = fake.date_of_birth(minimum_age=18, maximum_age=65)
    base_join_date = fake.date_between(start_date=datetime(2021, 1, 1), end_date=datetime(2024, 1, 1))
    
    base_customers.append({
        'name': base_name,
        'email': base_email,
        'phone': base_phone,
        'birthday': base_birthday,
        'join_date': base_join_date,
        'age': 2024 - base_birthday.year
    })

# Distribute customers across platforms
# 40% POS only, 30% UberEats only, 10% DoorDash only, 20% overlap
n_pos_only = 200
n_ubereats_only = 150
n_doordash_only = 50
n_overlap = 100

pos_customers = []
ubereats_customers = []
doordash_customers = []

# POS-only customers
for i in range(n_pos_only):
    cust = base_customers[i].copy()
    name, email, phone = apply_data_quality_issues(cust['name'], cust['email'], cust['phone'])
    
    pos_customers.append({
        'id': 1001 + i,
        'full_name': name,
        'phone_number': phone,
        'email': email,
        'join_date': cust['join_date'],
        'birthday': cust['birthday'] if random.random() > 0.1 else None,  # 10% null
        'loyalty_card_id': f"L{random.randint(100000, 999999)}",
        'preferred_store_id': random.randint(10, 99)
    })

# UberEats-only customers  
for i in range(n_ubereats_only):
    cust = base_customers[n_pos_only + i].copy()
    name, email, phone = apply_data_quality_issues(cust['name'], cust['email'], cust['phone'])
    
    first_name, last_name = cust['name'].split()[0], ' '.join(cust['name'].split()[1:])
    
    ubereats_customers.append({
        'customer_uuid': str(uuid.uuid4()),
        'first_name': first_name.lower() if random.random() > 0.5 else first_name,
        'last_name': last_name.lower() if random.random() > 0.5 else last_name,
        'email': email,
        'phone_number': phone,
        'signup_timestamp': datetime.combine(cust['join_date'], datetime.min.time()),
        'delivery_address': json.dumps([fake.address().replace('\n', ', '), fake.address().replace('\n', ', ')])
    })

# DoorDash-only customers
for i in range(n_doordash_only):
    cust = base_customers[n_pos_only + n_ubereats_only + i].copy()
    name, email, phone = apply_data_quality_issues(cust['name'], cust['email'], cust['phone'])
    
    username = cust['name'].lower().replace(' ', '') + str(random.randint(10, 99))
    
    doordash_customers.append({
        'user_id': 987654321 + i,
        'display_name': username,
        'primary_email': email,
        'phone_number': phone,
        'signup_date': cust['join_date'],
        'default_address': fake.address().replace('\n', ', '),
        'rating_given_avg': round(random.uniform(3.5, 5.0), 1),
        'referral_code_used': f"REF{random.randint(100, 999)}" if random.random() > 0.6 else None
    })

# Overlapping customers (appear in multiple platforms)
overlap_start = n_pos_only + n_ubereats_only + n_doordash_only
for i in range(n_overlap):
    cust = base_customers[overlap_start + i].copy()
    
    # Add to POS
    name_pos, email_pos, phone_pos = apply_data_quality_issues(cust['name'], cust['email'], cust['phone'])
    pos_customers.append({
        'id': 1001 + n_pos_only + i,
        'full_name': name_pos,
        'phone_number': phone_pos,
        'email': email_pos,
        'join_date': cust['join_date'],
        'birthday': cust['birthday'] if random.random() > 0.1 else None,
        'loyalty_card_id': f"L{random.randint(100000, 999999)}",
        'preferred_store_id': random.randint(10, 99)
    })
    
    # Add to UberEats (same person, different format)
    name_ue, email_ue, phone_ue = apply_data_quality_issues(cust['name'], cust['email'], cust['phone'])
    first_name, last_name = cust['name'].split()[0], ' '.join(cust['name'].split()[1:])
    ubereats_customers.append({
        'customer_uuid': str(uuid.uuid4()),
        'first_name': first_name.lower(),
        'last_name': last_name.lower(),
        'email': email_ue,
        'phone_number': phone_ue,
        'signup_timestamp': datetime.combine(cust['join_date'], datetime.min.time()),
        'delivery_address': json.dumps([fake.address().replace('\n', ', ')])
    })
    
    # 50% also on DoorDash
    if i < n_overlap // 2:
        name_dd, email_dd, phone_dd = apply_data_quality_issues(cust['name'], cust['email'], cust['phone'])
        username = cust['name'].lower().replace(' ', '') + str(random.randint(10, 99))
        doordash_customers.append({
            'user_id': 987654321 + n_doordash_only + i,
            'display_name': username,
            'primary_email': email_dd,
            'phone_number': phone_dd,
            'signup_date': cust['join_date'],
            'default_address': fake.address().replace('\n', ', '),
            'rating_given_avg': round(random.uniform(3.5, 5.0), 1),
            'referral_code_used': None
        })

# Save customer data
df_pos_customers = pd.DataFrame(pos_customers)
df_ubereats_customers = pd.DataFrame(ubereats_customers)
df_doordash_customers = pd.DataFrame(doordash_customers)

df_pos_customers.to_csv('bronze_data/POS_Customer.csv', index=False)
df_ubereats_customers.to_csv('bronze_data/UberEats_Customer.csv', index=False)
df_doordash_customers.to_csv('bronze_data/DoorDash_Customer.csv', index=False)

print(f"✅ Generated POS_Customer.csv ({len(df_pos_customers)} customers)")
print(f"✅ Generated UberEats_Customer.csv ({len(df_ubereats_customers)} customers)")
print(f"✅ Generated DoorDash_Customer.csv ({len(df_doordash_customers)} customers)")

# ============================================================================
# INTERACTION DATA (Email, SMS, AppPush)
# ============================================================================

# Generate interactions FIRST (they need to exist before orders reference them)
email_interactions = []
sms_interactions = []
apppush_interactions = []

# Email interactions (600 total)
for i in range(600):
    customer = random.choice(pos_customers)
    sent_time = fake.date_time_between(start_date=datetime(2024, 1, 1), end_date=datetime(2024, 12, 31))
    
    # 40% click, 20% purchase, 40% no action
    action_choice = random.choices(['click', 'purchase', None], weights=[0.4, 0.2, 0.4])[0]
    
    email_interactions.append({
        'id': f"email_{str(i+1).zfill(3)}",
        'customer_id': customer['id'],
        'sent_time': sent_time,
        'subject': random.choice([
            'Your exclusive KFC offer!',
            '🍗 20% off your next order',
            'New Zinger Combo - Try it today!',
            'Limited time: Family Feast Deal'
        ]),
        'link': 'https://kfc.com/deal',
        'email': customer['email'],
        'event_action': action_choice
    })

# SMS interactions (500 total) - BEST PERFORMING CHANNEL
for i in range(500):
    customer = random.choice(pos_customers)
    sent_time = fake.date_time_between(start_date=datetime(2024, 1, 1), end_date=datetime(2024, 12, 31))
    
    # 45% click, 25% purchase (highest conversion!), 30% no action
    action_choice = random.choices(['click', 'purchase', None], weights=[0.45, 0.25, 0.30])[0]
    
    sms_interactions.append({
        'id': f"sms_{str(i+1).zfill(3)}",
        'customer_id': customer['id'],
        'sent_time': sent_time,
        'message': random.choice([
            'Get 20% off your next meal!',
            '🔥 Hot deal: Zinger Burger $7.95',
            'Flash sale! 25% off all combos today',
            'Your loyalty reward: Free fries with any order'
        ]),
        'event_action': action_choice
    })

# AppPush interactions (400 total)
for i in range(400):
    customer = random.choice(pos_customers)
    sent_time = fake.date_time_between(start_date=datetime(2024, 1, 1), end_date=datetime(2024, 12, 31))
    
    # 30% click, 15% purchase, 55% no action
    action_choice = random.choices(['click', 'purchase', None], weights=[0.30, 0.15, 0.55])[0]
    
    apppush_interactions.append({
        'id': f"apppush_{str(i+1).zfill(3)}",
        'customer_id': customer['id'],
        'promo_id': f"c{random.randint(1, 10)}",
        'sent_time': sent_time,
        'title': 'New Combo Alert!',
        'message': random.choice([
            'Try our Zinger + Fries combo today!',
            'Family Feast - Perfect for dinner',
            'Hot Wings special - Order now',
            'Popcorn Chicken Box - Limited time'
        ]),
        'event_action': action_choice
    })

df_email = pd.DataFrame(email_interactions)
df_sms = pd.DataFrame(sms_interactions)
df_apppush = pd.DataFrame(apppush_interactions)

df_email.to_csv('bronze_data/Email_Interaction.csv', index=False)
df_sms.to_csv('bronze_data/SMS_Interaction.csv', index=False)
df_apppush.to_csv('bronze_data/AppPush_Interaction.csv', index=False)

print(f"✅ Generated Email_Interaction.csv ({len(df_email)} interactions)")
print(f"✅ Generated SMS_Interaction.csv ({len(df_sms)} interactions)")
print(f"✅ Generated AppPush_Interaction.csv ({len(df_apppush)} interactions)")

# ============================================================================
# ORDER AND ORDER ITEM GENERATION
# ============================================================================

# Get interactions that resulted in purchases for event_id linking
purchase_interactions = (
    [(e['id'], e['sent_time']) for e in email_interactions if e['event_action'] == 'purchase'] +
    [(s['id'], s['sent_time']) for s in sms_interactions if s['event_action'] == 'purchase'] +
    [(a['id'], a['sent_time']) for a in apppush_interactions if a['event_action'] == 'purchase']
)

def generate_order_items(order_id, customer_age, is_combo_order, order_format='POS'):
    """Generate order items with intentional patterns"""
    items = []
    
    # Age-based preferences
    if customer_age <= 25:
        prefer_combo = 0.6  # Young people prefer combos
    elif customer_age <= 35:
        prefer_combo = 0.5
    else:
        prefer_combo = 0.35  # Older prefer individual items
    
    # Override with parameter
    is_combo = is_combo_order if random.random() < prefer_combo else not is_combo_order
    
    if is_combo:
        # Order a combo
        combo = random.choices(
            combos_data,
            weights=[0.45, 0.15, 0.20, 0.10, 0.10],  # Zinger Combo is most popular
            k=1
        )[0]
        
        original_amount = combo['combo_price']
        
        # Discount rates - 15-20% performs best for Zinger Combo
        if combo['combo_id'] == 'cmb-001':  # Zinger Combo
            discount_rate = random.choices(
                [0, 0.10, 0.15, 0.18, 0.20, 0.25],
                weights=[0.15, 0.15, 0.25, 0.20, 0.20, 0.05],  # 15-20% weighted higher
                k=1
            )[0]
        else:
            discount_rate = random.choice([0, 0.10, 0.15, 0.20, 0.25])
        
        net_amount = original_amount * (1 - discount_rate)
        
        if order_format == 'POS':
            items.append({
                'order_item_id': str(uuid.uuid4()),
                'order_id': order_id,
                'product_id': None,
                'combo_id': combo['combo_id'],
                'discount_rate': discount_rate,
                'quantity': 1,
                'Original_amount': original_amount,
                'Net_amount': round(net_amount, 2)
            })
        elif order_format == 'UberEats':
            items.append({
                'order_item_uuid': str(uuid.uuid4()),
                'order_uuid': order_id,
                'product_ID': combo['combo_name'],  # Name as text for UberEats
                'combo_id': None,
                'discount_rate': discount_rate,
                'quantity': 1,
                'Original_amount': original_amount,
                'Net_amount': round(net_amount, 2)
            })
        else:  # DoorDash
            items.append({
                'order_item_id': 444444 + len(items),
                'order_id': order_id,
                'product_id': combo['combo_name'],  # Name as text
                'combo_id': None,
                'qty': 1,
                'discount_rate': discount_rate,
                'Original_amount': original_amount,
                'Net_amount': round(net_amount, 2)
            })
    else:
        # Order individual items
        # Zinger Burger is the star - 40% of individual orders include it
        include_zinger = random.random() < 0.40
        
        if include_zinger:
            product = products_data[0]  # Zinger Burger
        else:
            # Other products with decreasing weights
            product = random.choices(
                products_data[1:],
                weights=[0.15, 0.15, 0.12, 0.10, 0.08, 0.08, 0.08, 0.06, 0.06, 0.04, 0.03, 0.02, 0.02, 0.01,0.01],
                k=1
            )[0]
        
        original_amount = product['price']
        
        # Better discount rates for Zinger
        if product['product_id'] == 'prd-001':  # Zinger
            discount_rate = random.choices(
                [0, 0.10, 0.15, 0.18, 0.20, 0.25],
                weights=[0.15, 0.15, 0.25, 0.20, 0.20, 0.05],
                k=1
            )[0]
        else:
            discount_rate = random.choice([0, 0.10, 0.15, 0.20, 0.25])
        
        net_amount = original_amount * (1 - discount_rate)
        
        if order_format == 'POS':
            items.append({
                'order_item_id': str(uuid.uuid4()),
                'order_id': order_id,
                'product_id': product['product_id'],
                'combo_id': None,
                'discount_rate': discount_rate,
                'quantity': 1,
                'Original_amount': original_amount,
                'Net_amount': round(net_amount, 2)
            })
        elif order_format == 'UberEats':
            items.append({
                'order_item_uuid': str(uuid.uuid4()),
                'order_uuid': order_id,
                'product_ID': product['name'],
                'combo_id': None,
                'discount_rate': discount_rate,
                'quantity': 1,
                'Original_amount': original_amount,
                'Net_amount': round(net_amount, 2)
            })
        else:  # DoorDash
            items.append({
                'order_item_id': 444444 + len(items),
                'order_id': order_id,
                'product_id': product['name'],
                'combo_id': None,
                'qty': 1,
                'discount_rate': discount_rate,
                'Original_amount': original_amount,
                'Net_amount': round(net_amount, 2)
            })
        
        # MULTIPLE CO-PURCHASE PATTERNS for better visualization
        
        # Pattern 1: 70% chance to add Fries if Zinger was ordered (strongest pattern)
        if include_zinger and random.random() < 0.70:
            fries = products_data[8]  # Regular Fries
            original_amount = fries['price']
            discount_rate = random.choice([0, 0.10, 0.15])
            net_amount = original_amount * (1 - discount_rate)
            
            if order_format == 'POS':
                items.append({
                    'order_item_id': str(uuid.uuid4()),
                    'order_id': order_id,
                    'product_id': fries['product_id'],
                    'combo_id': None,
                    'discount_rate': discount_rate,
                    'quantity': 1,
                    'Original_amount': original_amount,
                    'Net_amount': round(net_amount, 2)
                })
            elif order_format == 'UberEats':
                items.append({
                    'order_item_uuid': str(uuid.uuid4()),
                    'order_uuid': order_id,
                    'product_ID': fries['name'],
                    'combo_id': None,
                    'discount_rate': discount_rate,
                    'quantity': 1,
                    'Original_amount': original_amount,
                    'Net_amount': round(net_amount, 2)
                })
            else:  # DoorDash
                items.append({
                    'order_item_id': 444444 + len(items) * 100,
                    'order_id': order_id,
                    'product_id': fries['name'],
                    'combo_id': None,
                    'qty': 1,
                    'discount_rate': discount_rate,
                    'Original_amount': original_amount,
                    'Net_amount': round(net_amount, 2)
                })
        
        # Pattern 2: 50% chance to add Coleslaw with 3pc/6pc Chicken (medium pattern)
        if product['product_id'] in ['prd-004', 'prd-005'] and random.random() < 0.50:
            coleslaw = products_data[10]  # Coleslaw
            original_amount = coleslaw['price']
            discount_rate = random.choice([0, 0.10, 0.15])
            net_amount = original_amount * (1 - discount_rate)
            
            if order_format == 'POS':
                items.append({
                    'order_item_id': str(uuid.uuid4()),
                    'order_id': order_id,
                    'product_id': coleslaw['product_id'],
                    'combo_id': None,
                    'discount_rate': discount_rate,
                    'quantity': 1,
                    'Original_amount': original_amount,
                    'Net_amount': round(net_amount, 2)
                })
            elif order_format == 'UberEats':
                items.append({
                    'order_item_uuid': str(uuid.uuid4()),
                    'order_uuid': order_id,
                    'product_ID': coleslaw['name'],
                    'combo_id': None,
                    'discount_rate': discount_rate,
                    'quantity': 1,
                    'Original_amount': original_amount,
                    'Net_amount': round(net_amount, 2)
                })
            else:  # DoorDash
                items.append({
                    'order_item_id': 444444 + len(items) * 100,
                    'order_id': order_id,
                    'product_id': coleslaw['name'],
                    'combo_id': None,
                    'qty': 1,
                    'discount_rate': discount_rate,
                    'Original_amount': original_amount,
                    'Net_amount': round(net_amount, 2)
                })
        
        # Pattern 3: 55% chance to add Pepsi with Hot Wings (medium-high pattern)
        if product['product_id'] == 'prd-007' and random.random() < 0.55:
            pepsi = products_data[13]  # Pepsi
            original_amount = pepsi['price']
            discount_rate = random.choice([0, 0.10])
            net_amount = original_amount * (1 - discount_rate)
            
            if order_format == 'POS':
                items.append({
                    'order_item_id': str(uuid.uuid4()),
                    'order_id': order_id,
                    'product_id': pepsi['product_id'],
                    'combo_id': None,
                    'discount_rate': discount_rate,
                    'quantity': 1,
                    'Original_amount': original_amount,
                    'Net_amount': round(net_amount, 2)
                })
            elif order_format == 'UberEats':
                items.append({
                    'order_item_uuid': str(uuid.uuid4()),
                    'order_uuid': order_id,
                    'product_ID': pepsi['name'],
                    'combo_id': None,
                    'discount_rate': discount_rate,
                    'quantity': 1,
                    'Original_amount': original_amount,
                    'Net_amount': round(net_amount, 2)
                })
            else:  # DoorDash
                items.append({
                    'order_item_id': 444444 + len(items) * 100,
                    'order_id': order_id,
                    'product_id': pepsi['name'],
                    'combo_id': None,
                    'qty': 1,
                    'discount_rate': discount_rate,
                    'Original_amount': original_amount,
                    'Net_amount': round(net_amount, 2)
                })
        
        # Pattern 4: 40% chance to add Corn with Popcorn Chicken (weaker pattern)
        if product['product_id'] == 'prd-008' and random.random() < 0.40:
            corn = products_data[12]  # Corn
            original_amount = corn['price']
            discount_rate = random.choice([0, 0.10])
            net_amount = original_amount * (1 - discount_rate)
            
            if order_format == 'POS':
                items.append({
                    'order_item_id': str(uuid.uuid4()),
                    'order_id': order_id,
                    'product_id': corn['product_id'],
                    'combo_id': None,
                    'discount_rate': discount_rate,
                    'quantity': 1,
                    'Original_amount': original_amount,
                    'Net_amount': round(net_amount, 2)
                })
            elif order_format == 'UberEats':
                items.append({
                    'order_item_uuid': str(uuid.uuid4()),
                    'order_uuid': order_id,
                    'product_ID': corn['name'],
                    'combo_id': None,
                    'discount_rate': discount_rate,
                    'quantity': 1,
                    'Original_amount': original_amount,
                    'Net_amount': round(net_amount, 2)
                })
            else:  # DoorDash
                items.append({
                    'order_item_id': 444444 + len(items) * 100,
                    'order_id': order_id,
                    'product_id': corn['name'],
                    'combo_id': None,
                    'qty': 1,
                    'discount_rate': discount_rate,
                    'Original_amount': original_amount,
                    'Net_amount': round(net_amount, 2)
                })
    
    return items

# Generate POS Orders (40% of 2000 = 800 orders)
pos_orders = []
pos_order_items = []
order_id_counter = 5001

for i in range(800):
    customer = random.choice(pos_customers)
    
    # More orders in Nov-Dec (Christmas season)
    if random.random() < 0.35:  # 35% in Nov-Dec
        order_time = fake.date_time_between(start_date=datetime(2024, 11, 1), end_date=datetime(2024, 12, 31))
    else:
        order_time = fake.date_time_between(start_date=datetime(2024, 1, 1), end_date=datetime(2024, 10, 31))
    
    # 30% of orders linked to marketing interactions
    event_id = None
    if random.random() < 0.30 and purchase_interactions:
        event_id = random.choice(purchase_interactions)[0]
    
    # 95% paid, 5% cancelled
    status = 'PAID' if random.random() > 0.05 else 'CANCELLED'
    
    # Generate items for this order
    customer_age = 2024 - (customer['birthday'].year if customer['birthday'] else 1985)
    items = generate_order_items(order_id_counter, customer_age, random.choice([True, False]), 'POS')
    
    total_amount = sum(item['Net_amount'] for item in items)
    
    pos_orders.append({
        'order_id': order_id_counter,
        'customer_id': customer['id'],
        'order_time': order_time,
        'status': status,
        'total_amount': round(total_amount, 2),
        'event_id': event_id
    })
    
    pos_order_items.extend(items)
    order_id_counter += 1

# Generate UberEats Orders (30% of 2000 = 600 orders)
ubereats_orders = []
ubereats_order_items = []

for i in range(600):
    customer = random.choice(ubereats_customers)
    
    if random.random() < 0.35:
        created_at = fake.date_time_between(start_date=datetime(2024, 11, 1), end_date=datetime(2024, 12, 31))
    else:
        created_at = fake.date_time_between(start_date=datetime(2024, 1, 1), end_date=datetime(2024, 10, 31))
    
    order_state = 'COMPLETED' if random.random() > 0.03 else 'FAILED'
    
    order_uuid = str(uuid.uuid4())
    
    # UberEats doesn't track marketing attribution
    items = generate_order_items(order_uuid, random.randint(18, 60), random.choice([True, False]), 'UberEats')
    
    total_amount = sum(item['Net_amount'] for item in items)
    
    ubereats_orders.append({
        'order_uuid': order_uuid,
        'customer_uuid': customer['customer_uuid'],
        'created_at': created_at,
        'order_state': order_state,
        'total_amount': round(total_amount, 2)
    })
    
    ubereats_order_items.extend(items)

# Generate DoorDash Orders (30% of 2000 = 600 orders)
doordash_orders = []
doordash_order_items = []
dd_order_id_counter = 8888888

for i in range(600):
    customer = random.choice(doordash_customers)
    
    if random.random() < 0.35:
        order_date = fake.date_time_between(start_date=datetime(2024, 11, 1), end_date=datetime(2024, 12, 31))
    else:
        order_date = fake.date_time_between(start_date=datetime(2024, 1, 1), end_date=datetime(2024, 10, 31))
    
    # 30% linked to marketing
    event_id = None
    if random.random() < 0.30 and purchase_interactions:
        event_id = random.choice(purchase_interactions)[0]
    
    status_code = 1 if random.random() > 0.02 else 0
    
    items = generate_order_items(dd_order_id_counter, random.randint(18, 60), random.choice([True, False]), 'DoorDash')
    
    total_cost = sum(item['Net_amount'] for item in items)
    
    doordash_orders.append({
        'dd_order_id': dd_order_id_counter,
        'dd_user_id': customer['user_id'],
        'order_date': order_date,
        'status_code': status_code,
        'total_cost': round(total_cost, 2),
        'event_id': event_id
    })
    
    doordash_order_items.extend(items)
    dd_order_id_counter += 1

# Save order data
df_pos_orders = pd.DataFrame(pos_orders)
df_ubereats_orders = pd.DataFrame(ubereats_orders)
df_doordash_orders = pd.DataFrame(doordash_orders)

df_pos_orders.to_csv('bronze_data/POS_Order.csv', index=False)
df_ubereats_orders.to_csv('bronze_data/UberEats_Order.csv', index=False)
df_doordash_orders.to_csv('bronze_data/DoorDash_Order.csv', index=False)

print(f"✅ Generated POS_Order.csv ({len(df_pos_orders)} orders)")
print(f"✅ Generated UberEats_Order.csv ({len(df_ubereats_orders)} orders)")
print(f"✅ Generated DoorDash_Order.csv ({len(df_doordash_orders)} orders)")

# Save order items
df_pos_order_items = pd.DataFrame(pos_order_items)
df_ubereats_order_items = pd.DataFrame(ubereats_order_items)
df_doordash_order_items = pd.DataFrame(doordash_order_items)

df_pos_order_items.to_csv('bronze_data/POS_Order_Item.csv', index=False)
df_ubereats_order_items.to_csv('bronze_data/UberEats_Order_Item.csv', index=False)
df_doordash_order_items.to_csv('bronze_data/DoorDash_Order_Item.csv', index=False)

print(f"✅ Generated POS_Order_Item.csv ({len(df_pos_order_items)} items)")
print(f"✅ Generated UberEats_Order_Item.csv ({len(df_ubereats_order_items)} items)")
print(f"✅ Generated DoorDash_Order_Item.csv ({len(df_doordash_order_items)} items)")

# ============================================================================
# GENERATE MAPPING DOCUMENT
# ============================================================================

mapping_doc = """# Bronze to Silver Mapping Document

## Overview
This document provides SQL transformation templates for converting Bronze layer data into standardized Silver layer entities.

## Customer Standardization

### Matching Logic
Customers are matched across platforms using:
- Email (case-insensitive, trimmed)
- Phone number (normalized: remove spaces, dashes, ensure +61 prefix)

### Data Quality Fixes
```sql
-- Normalize phone numbers
CASE 
    WHEN phone_number LIKE '04%' THEN CONCAT('+61', SUBSTRING(phone_number, 2))
    ELSE REPLACE(REPLACE(phone_number, ' ', ''), '-', '')
END AS normalized_phone

-- Normalize email
LOWER(TRIM(email)) AS normalized_email

-- Normalize name
TRIM(UPPER(full_name)) AS normalized_name
```

### POS Customer Transformation
```sql
SELECT 
    id AS source_customer_id,
    TRIM(full_name) AS name,
    LOWER(TRIM(email)) AS email,
    REPLACE(REPLACE(phone_number, '-', ''), ' ', '') AS phone_number,
    join_date,
    birthday,
    'POS' AS source_system
FROM POS_Customer
WHERE email IS NOT NULL  -- Handle nulls
```

### UberEats Customer Transformation
```sql
SELECT 
    customer_uuid AS source_customer_id,
    TRIM(CONCAT(UPPER(SUBSTRING(first_name, 1, 1)), LOWER(SUBSTRING(first_name, 2)), ' ',
                UPPER(SUBSTRING(last_name, 1, 1)), LOWER(SUBSTRING(last_name, 2)))) AS name,
    LOWER(TRIM(email)) AS email,
    REPLACE(REPLACE(phone_number, '-', ''), ' ', '') AS phone_number,
    DATE(signup_timestamp) AS join_date,
    NULL AS birthday,
    'UberEats' AS source_system
FROM UberEats_Customer
WHERE email IS NOT NULL
```

### DoorDash Customer Transformation
```sql
SELECT 
    user_id AS source_customer_id,
    TRIM(display_name) AS name,
    LOWER(TRIM(primary_email)) AS email,
    CASE 
        WHEN phone_number LIKE '04%' THEN CONCAT('+61', SUBSTRING(phone_number, 2))
        ELSE REPLACE(REPLACE(phone_number, ' ', ''), '-', '')
    END AS phone_number,
    signup_date AS join_date,
    NULL AS birthday,
    'DoorDash' AS source_system
FROM DoorDash_Customer
WHERE primary_email IS NOT NULL
```

## Order Standardization

### POS Order Transformation
```sql
SELECT 
    order_id AS source_order_id,
    customer_id AS source_customer_id,
    order_time AS order_timestamp,
    CASE 
        WHEN status = 'PAID' THEN 'done'
        WHEN status = 'CANCELLED' THEN 'failure'
        ELSE 'unknown'
    END AS order_status,
    total_amount,
    event_id,
    'In-Store' AS channel,
    'POS' AS source_system
FROM POS_Order
```

### UberEats Order Transformation
```sql
SELECT 
    order_uuid AS source_order_id,
    customer_uuid AS source_customer_id,
    created_at AS order_timestamp,
    CASE 
        WHEN order_state = 'COMPLETED' THEN 'done'
        WHEN order_state = 'FAILED' THEN 'failure'
        ELSE 'unknown'
    END AS order_status,
    total_amount,
    NULL AS event_id,
    'UberEats' AS channel,
    'UberEats' AS source_system
FROM UberEats_Order
```

### DoorDash Order Transformation
```sql
SELECT 
    dd_order_id AS source_order_id,
    dd_user_id AS source_customer_id,
    order_date AS order_timestamp,
    CASE 
        WHEN status_code = 1 THEN 'done'
        WHEN status_code = 0 THEN 'created'
        ELSE 'unknown'
    END AS order_status,
    total_cost AS total_amount,
    event_id,
    'DoorDash' AS channel,
    'DoorDash' AS source_system
FROM DoorDash_Order
```

## Order Item Standardization

### POS Order Item
```sql
SELECT 
    order_item_id,
    order_id,
    product_id,
    combo_id,
    quantity,
    discount_rate,
    Original_amount,
    Net_amount,
    'POS' AS source_system
FROM POS_Order_Item
```

### UberEats Order Item
```sql
SELECT 
    order_item_uuid AS order_item_id,
    order_uuid AS order_id,
    -- Match product_ID (text) to Product table via name lookup
    (SELECT product_id FROM KFC_PRODUCT WHERE name = product_ID) AS product_id,
    combo_id,
    quantity,
    discount_rate,
    Original_amount,
    Net_amount,
    'UberEats' AS source_system
FROM UberEats_Order_Item
```

### DoorDash Order Item
```sql
SELECT 
    order_item_id,
    order_id,
    -- Match product_id (text) to Product table via name lookup
    (SELECT product_id FROM KFC_PRODUCT WHERE name = product_id) AS product_id,
    combo_id,
    qty AS quantity,
    discount_rate,
    Original_amount,
    Net_amount,
    'DoorDash' AS source_system
FROM DoorDash_Order_Item
```

## Interaction Consolidation

### Email Interaction
```sql
SELECT 
    id AS event_id,
    customer_id,
    sent_time AS event_timestamp,
    'Email' AS channel,
    subject AS content,
    event_action AS event_type
FROM Email_Interaction
```

### SMS Interaction
```sql
SELECT 
    id AS event_id,
    customer_id,
    sent_time AS event_timestamp,
    'SMS' AS channel,
    message AS content,
    event_action AS event_type
FROM SMS_Interaction
```

### AppPush Interaction
```sql
SELECT 
    id AS event_id,
    customer_id,
    sent_time AS event_timestamp,
    'AppPush' AS channel,
    CONCAT(title, ': ', message) AS content,
    event_action AS event_type
FROM AppPush_Interaction
```

## Key Patterns in Mock Data

### Engineered Insights
1. **Zinger Burger** is the top-selling product (40% higher sales volume)
2. **15-20% discount rate** shows best performance for Zinger Burger
3. **SMS channel** has highest engagement (45% click) and conversion rate (25%)
4. **Fries** co-purchased with Zinger Burger 70% of the time
5. Age groups:
   - 18-25: Prefer combos (60%)
   - 26-35: Mixed preferences
   - 36-50: Prefer individual items (65%)

### Data Quality Issues
- Phone formats: "+61 4XX XXX XXX", "+61-4XX-XXX-XXX", "04XXXXXXXX"
- Email case variations: "user@email.com", "USER@EMAIL.COM", "User@Email.Com"
- Extra whitespace in names and emails
- 5% null emails, 10% null birthdays
- 30% customer overlap across platforms (same email/phone, different formats)

### Marketing Attribution
- 30% of POS and DoorDash orders linked to marketing via event_id
- UberEats orders do not track marketing attribution
- SMS generates 25% conversion (best), Email 20%, AppPush 15%
"""

with open('bronze_data/MAPPING_DOCUMENT.md', 'w') as f:
    f.write(mapping_doc)

print("✅ Generated MAPPING_DOCUMENT.md")

# ============================================================================
# SUMMARY STATISTICS
# ============================================================================

print("\n" + "=" * 60)
print("📊 DATA GENERATION SUMMARY")
print("=" * 60)

print(f"\n👥 CUSTOMERS:")
print(f"   POS: {len(df_pos_customers)}")
print(f"   UberEats: {len(df_ubereats_customers)}")
print(f"   DoorDash: {len(df_doordash_customers)}")
print(f"   Overlapping: ~{n_overlap} customers across platforms")

print(f"\n🛒 ORDERS:")
print(f"   POS: {len(df_pos_orders)} ({len(df_pos_orders)/20:.1f}% of total)")
print(f"   UberEats: {len(df_ubereats_orders)} ({len(df_ubereats_orders)/20:.1f}% of total)")
print(f"   DoorDash: {len(df_doordash_orders)} ({len(df_doordash_orders)/20:.1f}% of total)")
print(f"   Total: {len(df_pos_orders) + len(df_ubereats_orders) + len(df_doordash_orders)}")

print(f"\n📦 ORDER ITEMS:")
print(f"   POS: {len(df_pos_order_items)}")
print(f"   UberEats: {len(df_ubereats_order_items)}")
print(f"   DoorDash: {len(df_doordash_order_items)}")
print(f"   Total: {len(df_pos_order_items) + len(df_ubereats_order_items) + len(df_doordash_order_items)}")

print(f"\n📱 INTERACTIONS:")
print(f"   Email: {len(df_email)} (20% conversion)")
print(f"   SMS: {len(df_sms)} (25% conversion - BEST!)")
print(f"   AppPush: {len(df_apppush)} (15% conversion)")

print(f"\n🍔 PRODUCTS & COMBOS:")
print(f"   Products: {len(df_products)}")
print(f"   Combos: {len(df_combos)}")

print("\n✨ INTENTIONAL PATTERNS:")
print("   ✓ Zinger Burger is top seller")
print("   ✓ 15-20% discount performs best")
print("   ✓ SMS has highest engagement & conversion")
print("   ✓ Fries co-purchased with Zinger 70% of the time")
print("   ✓ Age-based purchasing patterns included")

print("\n🔧 DATA QUALITY ISSUES:")
print("   ✓ Phone number format variations")
print("   ✓ Email case inconsistencies")
print("   ✓ Extra whitespace in names/emails")
print("   ✓ 5% null emails, 10% null birthdays")
print("   ✓ Customer deduplication scenarios")

print("\n✅ All files saved to 'bronze_data/' folder")
print("=" * 60)