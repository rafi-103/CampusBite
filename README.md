# CampusBite — IUB CSE464 Food Ordering with Kitchen Dashboard

A complete, production-ready, two-sided campus ordering application built with Flutter & Firebase/Firestore for IUB CSE464.

Customers browse menus, build a cart and place orders for counter pickup. Behind the counter, kitchen staff see incoming orders live and advance each order through preparation stages with one tap.

---

## 📋 Fulfilled Requirements Matrix

### 1. Account & Roles
- [x] **Registration & Login**: Name, email, password. Default role is customer.
- [x] **Kitchen Staff Role**: Accounts are linked to a restaurant by checking if the user's ID is in the restaurant document's `staffIds` array.
- [x] **No Access Guard**: Non-staff users attempting to open kitchen screens see an explicit "Access Denied" screen.

### 2. Customer: Menu Tab
- [x] **List of Cafeterias/Stalls**: 4 seeded stalls (`IUB Green Canteen`, `Campus Chill & Grill`, `North Tower Deli`, `Dosa & Chai Corner`).
- [x] **Grouped by Category**: Tapping a restaurant displays its menu items cleanly grouped under category headers (e.g. *Main Meals*, *Burgers & Wraps*, *Beverages*, *Sandwiches*, *Pastas*, *Breakfast*).
- [x] **Menu Items**: Displays name, description, price (formatted in ৳ BDT), veg/non-veg indicator icon, and availability toggle.
- [x] **Greyed-out Sold Out Items**: Unavailable items are greyed out (`Opacity: 0.55`) with a "Sold Out" tag and disabled add button.
- [x] **Search & Filters**: Search within a restaurant menu and toggle a "Vegetarian only" filter chip.
- [x] **Closed Restaurant Handling**: If `isOpen == false`, menu remains viewable, but ordering is disabled with a prominent banner and disabled "+ ADD" buttons.

### 3. Customer: Cart
- [x] **Item Operations**: Add, remove, and change quantity (clamped strictly between 1 and 20).
- [x] **Optional Note per Item**: Add or edit custom cooking/preparation notes per item (e.g. "no onions", "less spicy").
- [x] **Live Cart Total**: Subtotal and order total update live with every addition or change.
- [x] **Restaurant Lock & Switch Protection**: Adding an item from another restaurant prompts for confirmation: *"Switch restaurant? Your current cart will be cleared."*
- [x] **Cart Persistence**: Cart survives app restarts via `SharedPreferences`.
- [x] **Pickup Slot Selection**: Choose pickup time slot: **ASAP (Immediate prep)**, **+15 mins**, **+30 mins**, or **+45 mins**.
- [x] **Payment Option**: Pay-at-counter clearly displayed.

### 4. Customer: Orders Tab
- [x] **Active Order Card**: Displays the live active order at the top.
- [x] **Live Status Timeline Stepper**: 5-stage visual progress stepper (`Placed` → `Accepted` → `Preparing` → `Ready for Pickup` → `Completed`) with real-time status updates without manual refreshing.
- [x] **Cancellation Rules**: Customer cancellation is allowed **only while the order is still Placed**.
- [x] **Reorder Button**: Copies all items, restaurant, and notes from a past order back into the cart.
- [x] **Order History Pagination**: Completed/cancelled orders accumulate in a paged list with a "Load More Orders" button.

### 5. Kitchen Mode
- [x] **Live Board with Swipeable Tabs**: 4 tabs on mobile: **New** (`placed`), **Prep** (`accepted`, `preparing`), **Ready** (`ready`), and **History** (`completed`, `cancelled`).
- [x] **Detailed Order Cards**: Order number (e.g. `#014`), customer name, items with quantities and prices, item notes highlighted in callout boxes, pickup time slot, and **live elapsed time since placed** (e.g. *"4m ago"*).
- [x] **One-Tap Status Advancement**: One-tap buttons directly on each order card:
  - `placed` → One-tap **"Accept Order"** or **"Reject"** (with reason prompt).
  - `accepted` → One-tap **"Start Preparing"**.
  - `preparing` → One-tap **"Ready for Pickup"**.
  - `ready` → One-tap **"Mark Completed on Pickup"**.
- [x] **Menu Manager**:
  - Add new menu items (Name, Description, Category, Price in BDT, Veg checkbox).
  - Edit existing menu items (Name, Description, Category, Price, Veg).
  - Toggle availability switch ("Available" ⇄ "Sold out").

### 6. Profile Tab
- [x] **Profile Details**: Displays User Name, Email, and role badge.
- [x] **Order Count**: Real-time counter of total orders placed by this user.
- [x] **Kitchen Navigation**: Staff can switch directly into their assigned restaurant dashboard.
- [x] **Logout**: Clean session sign out returning to `AuthGate`.

---

## 🛡️ Edge Cases Handled

1. **Item becomes unavailable while in customer cart**:
   - Flagged at checkout with a red warning banner and highlighted card; order placement is blocked until the item is removed. Includes a 1-tap "Remove Sold Out" button.
2. **Price changes between adding to cart and ordering**:
   - Detected during checkout transaction; displays a clear price update dialog showing old vs new price and asks for confirmation to update the cart.
3. **Customer taps "Place order" twice**:
   - Button is locked immediately upon first tap with a `busy` guard, preventing duplicate orders.
4. **Customer cancels at the same moment the kitchen accepts**:
   - Resolved atomically inside a Firestore transaction. The loser sees an explanatory message: *"Cannot cancel: Order was already accepted by the kitchen."* or *"Order was cancelled by the customer."*
5. **Kitchen rejects an order**:
   - Rejection prompts for a required reason. Order status moves to `cancelled`, and the customer sees the cancellation reason in their order card and history.
6. **Empty cart & Quantity constraints**:
   - Checkout is disabled when cart is empty. Quantity is validated strictly between 1 and 20.
7. **Kitchen user not linked to a restaurant**:
   - Renders a dedicated "Access Denied" screen explaining that the user's ID is not present in any restaurant's `staffIds`.
8. **Restaurant closed (`isOpen == false`)**:
   - Menu is fully viewable, but ordering is disabled (Add buttons disabled, closed banner shown, checkout blocked).
9. **Old completed orders accumulate**:
   - History is paged (initial page of 5 orders with "Load More" pagination).

---

## ⭐ Stretch Goals Implemented

- **Estimated Wait Time**: Dynamically calculated based on active queue length and order items count (e.g. `⏳ Est. wait: ~12 mins`).
- **Rating After Completion**: Customers can rate completed orders (1–5 stars) and submit optional feedback comments.
- **Daily Sales Summary for Staff**: Staff dashboard modal displaying today's total revenue (৳), completed orders count, active orders, and item sales breakdown.

---

## 🏗️ State Management Architecture (5 Providers)

1. `CampusAuthProvider` (extends `AuthProvider`): User session, profile, total order count, and kitchen staff role detection.
2. `MenuProvider`: Stream of restaurants, category grouping, search query, and vegetarian filter.
3. `CartProvider`: In-memory cart, quantities (1–20), item notes, restaurant lock, unavailable flags, and `SharedPreferences` persistence.
4. `OrderProvider`: Customer orders stream, active order timeline, transaction-based order placement, cancellation, reordering, rating, and pagination.
5. `KitchenProvider`: Incoming order stream per restaurant, live elapsed time, one-tap status advancement, rejection with reason, menu management, and daily sales summaries.

---

## 🧪 Testing

To run the full suite of automated unit and edge-case integration tests:

```bash
flutter test
```

All 13 tests pass with 100% success rate:
- Cart quantity clamping, notes, and totals
- Restaurant switch guard
- Unavailable item detection
- Daily sequential order counter transactions (`#001`, `#002`, etc.)
- Historic price snapshots
- Customer cancellation rules
- Concurrency conflict handling between customer and kitchen
- Rejection with reason
- Closed restaurant protection
- Price change detection
- Menu manager item creation, editing, and availability toggling
- Order rating and feedback

To run code analysis:
```bash
flutter analyze
# Output: No issues found!
```
