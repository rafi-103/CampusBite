/**
 * CampusBite — Live Cloud Firestore Seed Script (Project: campusbite-f59b0)
 *
 * Prerequisites:
 *   1. Enable Cloud Firestore & Email/Password Authentication in Firebase Console.
 *   2. Download a Service Account JSON key from:
 *      Firebase Console -> Project Settings -> Service Accounts -> Generate new private key
 *   3. Save it as `serviceAccountKey.json` (git-ignored) or set GOOGLE_APPLICATION_CREDENTIALS.
 *   4. Run:
 *        npm install firebase-admin
 *        node tool/seed_firestore.mjs
 *
 * Optionally pass staff UIDs via STAFF_UIDS=uid1,uid2 to grant Kitchen Board access.
 */

import { readFileSync, existsSync } from 'node:fs';
import { initializeApp, cert, applicationDefault } from 'firebase-admin/app';
import { getFirestore, FieldValue } from 'firebase-admin/firestore';

const keyPath = process.env.GOOGLE_APPLICATION_CREDENTIALS || './serviceAccountKey.json';
if (existsSync(keyPath)) {
  const serviceAccount = JSON.parse(readFileSync(keyPath, 'utf8'));
  initializeApp({ credential: cert(serviceAccount), projectId: 'campusbite-f59b0' });
} else {
  initializeApp({ credential: applicationDefault(), projectId: 'campusbite-f59b0' });
}

const db = getFirestore();
const now = new Date();
const todayKey = `${now.getFullYear()}-${String(now.getMonth() + 1).padStart(2, '0')}-${String(now.getDate()).padStart(2, '0')}`;
const staffIds = (process.env.STAFF_UIDS || '')
  .split(',')
  .map((s) => s.trim())
  .filter(Boolean);

const restaurants = [
  {
    id: 'rest_1',
    data: {
      name: 'IUB Green Canteen',
      description: 'Student cafeteria, fresh hot meals and daily specials',
      isOpen: true,
      staffIds,
      counterDate: todayKey,
      orderCounter: 0,
    },
    menuItems: {
      item_1: { name: 'Chicken Khichuri Platter', description: 'Moong dal khichuri with spiced roast chicken and boiled egg', category: 'Main Meals', price: 18000, isVeg: false, available: true },
      item_2: { name: 'Crispy Chicken Burger', description: 'Crispy chicken patty, lettuce, cheese and special sauce', category: 'Burgers', price: 15000, isVeg: false, available: true },
      item_3: { name: 'Egg Fried Rice Bowl', description: 'Wok tossed fried rice with vegetables and scrambled egg', category: 'Main Meals', price: 12000, isVeg: false, available: true },
      item_4: { name: 'Chilled Lemon Mint Tea', description: 'Refreshing cold brewed tea with fresh mint and lime', category: 'Beverages', price: 5000, isVeg: true, available: true },
      item_5: { name: 'Singara & Somosa Combo', description: 'Crispy golden pastries stuffed with spiced potatoes and peas', category: 'Snacks', price: 4000, isVeg: true, available: true },
      item_6: { name: 'Honey Glazed Donut', description: 'Freshly fried ring donut with sweet honey glaze', category: 'Bakery', price: 7000, isVeg: true, available: true },
      item_7: { name: 'Vegetable Pulao & Dal', description: 'Fragrant basmati pulao served with spiced yellow moong dal', category: 'Main Meals', price: 10000, isVeg: true, available: true },
      item_8: { name: 'Veggie Cheese Burger', description: 'Crispy garden vegetable patty with melted cheddar and lettuce', category: 'Burgers', price: 12000, isVeg: true, available: true },
      item_9: { name: 'Chicken Roll Paratha', description: 'Flaky paratha stuffed with spiced roasted chicken and onions', category: 'Snacks', price: 9000, isVeg: false, available: true },
    },
  },
  {
    id: 'rest_2',
    data: {
      name: 'Campus Chill & Grill',
      description: 'Grilled shawarmas, sandwiches and beverages',
      isOpen: true,
      staffIds,
      counterDate: todayKey,
      orderCounter: 0,
    },
    menuItems: {
      item_21: { name: 'Cheesy Beef Shawarma', description: 'Grilled spiced beef wrapped in pita with mozzarella', category: 'Main Meals', price: 20000, isVeg: false, available: true },
      item_22: { name: 'Cold Coffee with Ice Cream', description: 'Thick blended iced espresso with vanilla scoop', category: 'Beverages', price: 11000, isVeg: true, available: true },
      item_23: { name: 'BBQ Smokey Chicken Burger', description: 'Flame grilled BBQ chicken breast with caramelized onions', category: 'Burgers', price: 19000, isVeg: false, available: true },
      item_24: { name: 'Peri Peri Loaded Fries', description: 'Golden fries topped with peri-peri seasoning and cheese sauce', category: 'Snacks', price: 13000, isVeg: true, available: true },
      item_25: { name: 'Chocolate Fudge Brownie', description: 'Warm dark chocolate brownie with chocolate drizzle', category: 'Bakery', price: 9000, isVeg: true, available: true },
      item_26: { name: 'Grilled Chicken Rice Bowl', description: 'Juicy grilled chicken slices over buttered basmati rice', category: 'Main Meals', price: 18500, isVeg: false, available: true },
      item_27: { name: 'Paneer Tikka Rice Bowl', description: 'Chargrilled spiced paneer cubes served over herbed rice', category: 'Main Meals', price: 16000, isVeg: true, available: true },
      item_28: { name: 'Crispy Veg Supreme Burger', description: 'Golden herb potato-corn patty with jalapenos and cheese', category: 'Burgers', price: 14000, isVeg: true, available: true },
      item_29: { name: 'Spicy Chicken Wings (4 pcs)', description: 'Crispy glazed wings tossed in smoky chilli garlic sauce', category: 'Snacks', price: 15000, isVeg: false, available: true },
    },
  },
  {
    id: 'rest_3',
    data: {
      name: 'North Tower Deli',
      description: 'Artisanal sandwiches, pasta bowls, hot beverages and baked treats',
      isOpen: true,
      staffIds,
      counterDate: todayKey,
      orderCounter: 0,
    },
    menuItems: {
      item_31: { name: 'Grilled Chicken Panini', description: 'Sourdough toast with pesto, smoked chicken and melted cheddar', category: 'Snacks', price: 16000, isVeg: false, available: true },
      item_32: { name: 'Penne Alfredo Mushroom', description: 'Creamy garlic parmesan sauce with sauteed portobello mushrooms', category: 'Main Meals', price: 19000, isVeg: true, available: true },
      item_33: { name: 'Hazelnut Latte', description: 'Freshly steamed milk with double espresso shot and hazelnut syrup', category: 'Beverages', price: 9500, isVeg: true, available: true },
      item_34: { name: 'Club Sandwich Deluxe', description: 'Triple-layer toasted sandwich with chicken, egg and sliced cheese', category: 'Burgers', price: 17500, isVeg: false, available: true },
      item_35: { name: 'Blueberry Cream Muffin', description: 'Freshly baked muffin bursting with wild blueberries', category: 'Bakery', price: 8500, isVeg: true, available: true },
      item_36: { name: 'Peach Iced Tea', description: 'Chilled brewed iced tea infused with natural peach puree', category: 'Beverages', price: 8000, isVeg: true, available: true },
      item_37: { name: 'Chicken Pesto Pasta Bowl', description: 'Penne pasta tossed in basil pesto with grilled chicken breast', category: 'Main Meals', price: 21000, isVeg: false, available: true },
      item_38: { name: 'Avocado Veggie Burger', description: 'Toasted brioche bun with grilled vegetable patty and avocado spread', category: 'Burgers', price: 15000, isVeg: true, available: true },
    },
  },
  {
    id: 'rest_4',
    data: {
      name: 'Dosa & Chai Corner',
      description: 'South Asian street breakfast, crispy dosas, samosas and tea (Opens 8:00 AM)',
      isOpen: false,
      staffIds: [],
      counterDate: todayKey,
      orderCounter: 0,
    },
    menuItems: {
      item_41: { name: 'Masala Dosa with Chutney', description: 'Crispy fermented crepe stuffed with spiced potato mash and sambar', category: 'Main Meals', price: 11000, isVeg: true, available: true },
      item_42: { name: 'Karak Masala Chai', description: 'Slow-simmered milk tea with cardamom, cinnamon and cloves', category: 'Beverages', price: 3500, isVeg: true, available: true },
      item_43: { name: 'Butter Paneer Dosa', description: 'Golden crispy dosa loaded with spiced paneer and desi butter', category: 'Main Meals', price: 15000, isVeg: true, available: true },
      item_44: { name: 'Aloo Tikki Burger', description: 'Spiced potato patty with mint chutney and onions in toasted bun', category: 'Burgers', price: 9000, isVeg: true, available: true },
      item_45: { name: 'Sweet Gulab Jamun (2 pcs)', description: 'Warm milk solid dumplings soaked in rose cardamom sugar syrup', category: 'Bakery', price: 5000, isVeg: true, available: true },
      item_46: { name: 'Mango Lassi Shake', description: 'Rich yogurt smoothie blended with ripe sweet mango pulp', category: 'Beverages', price: 8500, isVeg: true, available: true },
      item_47: { name: 'Egg Masala Dosa', description: 'Crispy dosa layered with seasoned beaten egg and black pepper', category: 'Main Meals', price: 13000, isVeg: false, available: true },
      item_48: { name: 'Chicken Keema Samosa (2 pcs)', description: 'Golden fried pastry pockets filled with spiced minced chicken', category: 'Snacks', price: 6000, isVeg: false, available: true },
    },
  },
];

for (const rest of restaurants) {
  const restRef = db.collection('restaurants').doc(rest.id);
  await restRef.set({ ...rest.data, seededAt: FieldValue.serverTimestamp() }, { merge: true });
  for (const [itemId, itemData] of Object.entries(rest.menuItems)) {
    await restRef.collection('menuItems').doc(itemId).set(itemData, { merge: true });
  }
  console.log(`Seeded ${rest.data.name} (${Object.keys(rest.menuItems).length} menu items)`);
}
console.log('Done! All 4 restaurants & 24 menu items seeded into campusbite-f59b0.');
