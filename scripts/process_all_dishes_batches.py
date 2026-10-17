"""High-performance batch data hygiene processor for all database dishes.
Processes dataset in batches of 200 rows at a time, sanitizes, reorganizes, nullifies invalid rows,
and appends each batch to output files.
"""
import csv
import html
import json
import math
import os
import re
import sys
import time
from typing import Dict, Any, Optional, Tuple

sys.path.insert(0, '/Users/henry/crawl-menu/src')
from crawl_menu.extraction.hygiene import DishHygieneValidator
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[1]
INPUT_CSV = str(REPO_ROOT / 'data' / 'dishes_from_db.csv')
OUTPUT_JSONL = str(REPO_ROOT / 'data' / 'cleaned_dishes_all.jsonl')
OUTPUT_CSV = str(REPO_ROOT / 'data' / 'cleaned_dishes_all.csv')
BATCH_SIZE = 200

# Extra compiled patterns
COOKIE_TRACKING_PATTERN = re.compile(
    r'^(?:_ga|_gid|_gat|_clck|_clsk|__utm[a-z]|_gac_|_gali|comment_author.*|session|duration|ogp|ogpc|anonchk)$|'
    r'\b(?:cookie|clarity|google analytics|google tag manager|gtag|session recording|tracking)\b',
    re.IGNORECASE
)

URL_FILE_PATTERN = re.compile(
    r'\.(?:jpg|jpeg|png|gif|webp|svg|pdf|html|php|aspx?)\b|'
    r'https?://|www\.|policies\.google\.com|clarity\.microsoft\.com',
    re.IGNORECASE
)

ADDRESS_ZIP_PATTERN = re.compile(
    r'\b\d{1,5}\s+[A-Za-z0-9\s.,#-]+(?:St|Street|Rd|Road|Blvd|Boulevard|Ave|Avenue|Dr|Drive|Pkwy|Parkway|Hwy|Highway|Way|Lane|Ln|Ct|Court)\b|'
    r'\b(?:Dallas|Fort Worth|McKinney|Farmersville|DeSoto|Plano|Frisco|Greenville),\s*[A-Z]{2}\b|'
    r'\b\d{5}(?:-\d{4})?\b',
    re.IGNORECASE
)

PHONE_PATTERN = re.compile(
    r'(?:\+?1[-.\s]?)?\(?\d{3}\)?[-.\s]?\d{3}[-.\s]?\d{4}'
)

MAPS_TAG_PATTERN = re.compile(
    r'^(?:dog friendly|drink bar staff|fire pits|food trucks|full bar|kid friendly|live music|local hangout|outdoor seating|good for groups|casual|cozy|wheelchair accessible|fast service|great cocktails|sports|happy hour drinks|takeout|delivery|dine-in|curbside pickup)$',
    re.IGNORECASE
)

PURE_PRICE_PATTERN = re.compile(
    r'^\$?\s*\d+(?:\.\d{2})?(?:\s*(?:per child|per person|per adult|each|\/ea))?$',
    re.IGNORECASE
)

MENU_NUMBER_PATTERN = re.compile(
    r'^\d+[\.\)]\s*(?:[A-Za-z\s]+[-–—]\s*)?'
)

HINDI_NICKNAME_PATTERN = re.compile(
    r'^[0-9A-Za-z\s]+[-–—]\s*([A-Za-z\s]+(?:Paratha|Parantha|Tikka|Bhurji|Keema|Kebab|Chole|Curry|Dal|Rice))$',
    re.IGNORECASE
)

def clean_and_reorganize_row(row: Dict[str, str]) -> Tuple[Dict[str, Any], str]:
    dish_id = row['dish_id']
    raw_name = html.unescape(row.get('dish_name', '') or '').strip()
    raw_desc = html.unescape(row.get('description', '') or '').strip()
    raw_section = html.unescape(row.get('section_name', '') or '').strip()
    raw_price_str = (row.get('price', '') or '').strip()

    # Parse initial price
    price: Optional[float] = None
    if raw_price_str:
        try:
            p_clean = re.sub(r'[^\d.]', '', raw_price_str)
            if p_clean:
                price = float(p_clean)
        except ValueError:
            price = None

    # Check 1: Displaced price table (name is a price, e.g. "39.46" or "$15.46")
    if PURE_PRICE_PATTERN.match(raw_name):
        # Extract the numeric price from name
        p_match = re.search(r'\d+(?:\.\d{2})?', raw_name)
        extracted_price = float(p_match.group(0)) if p_match else None
        
        # Check if description holds a dish name
        if raw_desc and DishHygieneValidator.is_valid_dish(raw_desc, extracted_price, raw_section):
            # Reorganize: description is the dish!
            clean_name = DishHygieneValidator.sanitize_dish_name(raw_desc)
            clean_name = clean_name.title()
            canonical = clean_name.lower()
            return {
                'dish_id': dish_id,
                'dish_name': clean_name,
                'canonical_dish': canonical,
                'price': extracted_price,
                'description': raw_desc,
                'is_valid': True
            }, 'reorganized_price_in_name'
        else:
            # Fragmented price column or table cell -> invalid noise
            return {
                'dish_id': dish_id,
                'dish_name': None,
                'canonical_dish': None,
                'price': None,
                'description': None,
                'is_valid': False
            }, 'nullified_fragment_price'

    # Check 2: Raw name is empty or trivially short
    if not raw_name or len(raw_name) < 2:
        return {
            'dish_id': dish_id,
            'dish_name': None,
            'canonical_dish': None,
            'price': None,
            'description': None,
            'is_valid': False
        }, 'nullified_empty'

    # Check 3: Web tracking cookies / analytics
    if COOKIE_TRACKING_PATTERN.search(raw_name) or (raw_desc and COOKIE_TRACKING_PATTERN.search(raw_desc)):
        return {
            'dish_id': dish_id,
            'dish_name': None,
            'canonical_dish': None,
            'price': None,
            'description': None,
            'is_valid': False
        }, 'nullified_cookie'

    # Check 4: URL or file patterns
    if URL_FILE_PATTERN.search(raw_name):
        return {
            'dish_id': dish_id,
            'dish_name': None,
            'canonical_dish': None,
            'price': None,
            'description': None,
            'is_valid': False
        }, 'nullified_url_file'

    # Check 5: Phone numbers or addresses
    if PHONE_PATTERN.search(raw_name) or ADDRESS_ZIP_PATTERN.search(raw_name):
        return {
            'dish_id': dish_id,
            'dish_name': None,
            'canonical_dish': None,
            'price': None,
            'description': None,
            'is_valid': False
        }, 'nullified_contact_address'

    # Check 6: Google Maps review tags / amenities
    if MAPS_TAG_PATTERN.match(raw_name) or 'aggregated from Google Maps' in raw_desc:
        if not DishHygieneValidator.is_valid_dish(raw_name, price, raw_section) or MAPS_TAG_PATTERN.match(raw_name):
            return {
                'dish_id': dish_id,
                'dish_name': None,
                'canonical_dish': None,
                'price': None,
                'description': None,
                'is_valid': False
            }, 'nullified_maps_tag'

    # Check 7: Ratings, reviews, and testimonials
    if re.search(r'\b(?:five star review|review by|testimonials?|reviews carousel)\b', raw_name, re.IGNORECASE):
        return {
            'dish_id': dish_id,
            'dish_name': None,
            'canonical_dish': None,
            'price': None,
            'description': None,
            'is_valid': False
        }, 'nullified_review'

    # Check 8: DishHygieneValidator core rules
    if not DishHygieneValidator.is_valid_dish(raw_name, price, raw_section):
        return {
            'dish_id': dish_id,
            'dish_name': None,
            'canonical_dish': None,
            'price': None,
            'description': None,
            'is_valid': False
        }, 'nullified_validator'

    # --- Item is valid! Sanitize and normalize ---
    sanitized_name = DishHygieneValidator.sanitize_dish_name(raw_name)

    # Check for embedded price in name (e.g. "pigs in a blanket | 19" or "Burger - $14.50")
    price_in_name_match = re.search(r'[\s\-\|:]+\$?\s*(\d+(?:\.\d{2})?)$', sanitized_name)
    if price_in_name_match:
        extracted = float(price_in_name_match.group(1))
        if price is None and extracted > 0 and extracted < 500:
            price = extracted
        sanitized_name = re.sub(r'[\s\-\|:]+\$?\s*\d+(?:\.\d{2})?$', '', sanitized_name).strip()

    # Normalize Hindi/numbered names (e.g. "10. Hum Dono - Aloo Paneer" -> "Aloo Paneer Paratha")
    hindi_match = HINDI_NICKNAME_PATTERN.match(sanitized_name)
    if hindi_match:
        sanitized_name = hindi_match.group(1).strip()
    else:
        # Strip simple numbers "10. Aloo Paratha" -> "Aloo Paratha"
        sanitized_name = re.sub(r'^\d+[\.\)]\s*', '', sanitized_name).strip()

    # Title case format
    cleaned_dish_name = ' '.join(w.capitalize() if not w.isupper() or len(w) > 3 else w for w in sanitized_name.split())
    canonical_dish = sanitized_name.lower()

    # Clean description
    clean_desc = raw_desc if raw_desc and len(raw_desc) > 3 else None
    if clean_desc and URL_FILE_PATTERN.search(clean_desc):
        clean_desc = None

    return {
        'dish_id': dish_id,
        'dish_name': cleaned_dish_name,
        'canonical_dish': canonical_dish,
        'price': price,
        'description': clean_desc,
        'is_valid': True
    }, 'valid_dish'

def process_all_dishes():
    start_time = time.time()
    print(f'Starting full database hygiene pipeline on {INPUT_CSV}...')
    print(f'Batch size: {BATCH_SIZE} rows.')

    # Ensure output files are clean
    with open(OUTPUT_JSONL, 'w', encoding='utf-8') as f:
        pass
    with open(OUTPUT_CSV, 'w', newline='', encoding='utf-8') as f:
        writer = csv.writer(f)
        writer.writerow(['dish_id', 'dish_name', 'canonical_dish', 'price', 'description', 'is_valid'])

    total_rows = 0
    total_valid = 0
    total_nullified = 0
    batch_count = 0
    action_counts: Dict[str, int] = {}

    batch_records = []

    with open(INPUT_CSV, 'r', encoding='utf-8') as in_f:
        reader = csv.DictReader(in_f)
        for row in reader:
            total_rows += 1
            cleaned_rec, action = clean_and_reorganize_row(row)
            action_counts[action] = action_counts.get(action, 0) + 1

            if cleaned_rec['is_valid']:
                total_valid += 1
            else:
                total_nullified += 1

            batch_records.append(cleaned_rec)

            if len(batch_records) >= BATCH_SIZE:
                batch_count += 1
                # Append batch to JSONL
                with open(OUTPUT_JSONL, 'a', encoding='utf-8') as out_jsonl:
                    for rec in batch_records:
                        out_jsonl.write(json.dumps(rec) + '\n')

                # Append batch to CSV
                with open(OUTPUT_CSV, 'a', newline='', encoding='utf-8') as out_csv:
                    writer = csv.writer(out_csv)
                    for rec in batch_records:
                        writer.writerow([
                            rec['dish_id'],
                            rec['dish_name'] if rec['dish_name'] is not None else '',
                            rec['canonical_dish'] if rec['canonical_dish'] is not None else '',
                            rec['price'] if rec['price'] is not None else '',
                            rec['description'] if rec['description'] is not None else '',
                            rec['is_valid']
                        ])

                batch_records.clear()

                if batch_count % 200 == 0:
                    elapsed = time.time() - start_time
                    rate = total_rows / elapsed if elapsed > 0 else 0
                    print(f'[*] Batch {batch_count}: {total_rows} rows processed ({rate:.0f} rows/s). Valid: {total_valid}, Nullified: {total_nullified}')

    # Process final partial batch
    if batch_records:
        batch_count += 1
        with open(OUTPUT_JSONL, 'a', encoding='utf-8') as out_jsonl:
            for rec in batch_records:
                out_jsonl.write(json.dumps(rec) + '\n')

        with open(OUTPUT_CSV, 'a', newline='', encoding='utf-8') as out_csv:
            writer = csv.writer(out_csv)
            for rec in batch_records:
                writer.writerow([
                    rec['dish_id'],
                    rec['dish_name'] if rec['dish_name'] is not None else '',
                    rec['canonical_dish'] if rec['canonical_dish'] is not None else '',
                    rec['price'] if rec['price'] is not None else '',
                    rec['description'] if rec['description'] is not None else '',
                    rec['is_valid']
                ])
        batch_records.clear()

    total_time = time.time() - start_time
    print('\n[✓] Finished entire dataset hygiene!')
    print(f'Total rows processed: {total_rows}')
    print(f'Total batches: {batch_count}')
    print(f'Valid culinary items: {total_valid} ({total_valid / total_rows * 100:.1f}%)')
    print(f'Nullified noise rows: {total_nullified} ({total_nullified / total_rows * 100:.1f}%)')
    print(f'Elapsed time: {total_time:.2f} seconds ({total_rows / total_time:.0f} rows/s)')
    print('Action breakdown:')
    for act, cnt in sorted(action_counts.items(), key=lambda x: -x[1]):
        print(f'  - {act}: {cnt}')

if __name__ == '__main__':
    process_all_dishes()
