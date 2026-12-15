# P07 · Cairo Table project report

## Problem and users

A customer needs to see which meals are available, specify add-ons, and know when an order will arrive. The restaurant needs a current menu and one shared record of each order. The Android app supports customer accounts and one restaurant staff role. Orders are paid in cash at delivery and tracked through staff updates.

| Actor | Use cases |
| --- | --- |
| Customer | Register, sign in, reset password, edit profile, browse categories, customize meals, edit cart, place an order, and track current and past orders |
| Restaurant staff | Sign in, edit profile, create/read/update/delete categories and meals, review order details, and advance order status |

## Use-case diagram

~~~mermaid
flowchart LR
    C[Customer]
    S[Restaurant staff]
    subgraph A[Cairo Table]
      Account([Sign in, reset password, or edit profile])
      Register([Register a customer account])
      Browse([Browse and customize meals])
      Cart([Manage cart and place an order])
      Track([Track current and past orders])
      Menu([Manage categories and meals])
      Fulfill([Review orders and update their status])
    end
    C --- Account & Register & Browse & Cart & Track
    S --- Account & Menu & Fulfill
~~~

## Navigation diagram

~~~mermaid
flowchart TD
    Open[Launch app] --> Auth{Signed in?}
    Auth -- No --> Login[Login]
    Login --> Register[Registration]
    Login --> Reset[Password reset]
    Auth -- Yes --> Role{Account role}
    Login --> Role
    Register --> Role
    Role -- Customer --> Home[Home]
    Home <--> Menu[Menu]
    Menu --> Details[Meal details]
    Details -->|Add to cart| Menu
    Home <--> Cart[Cart]
    Cart -->|Edit customization| Details
    Cart --> Checkout[Checkout]
    Checkout --> Tracking[Order tracking]
    Home --> History[Order history]
    History --> Tracking
    Role -- Staff --> Staff[Staff dashboard]
    Staff --> Categories[Categories and category editor]
    Staff --> Meals[Meals and meal editor]
    Staff --> Orders[Orders and status editor]
    Home --> Profile[Profile]
    Staff --> Profile
    Profile -->|Sign out| Login
~~~

## Firestore design

| Collection | Example fields and types | Purpose |
| --- | --- | --- |
| `users/{uid}` | `name` string, `email` string, `role` string such as `customer` | Stores the profile under the Firebase Auth UID. Only an administrator can assign staff. |
| `categories/{id}` | `name` string such as `Main plates`, `mealCount` integer | Groups menu items. The count is changed in the same transaction as meal creation, moves, and deletion. |
| `meals/{id}` | `categoryId` string, `name` string, `description` string, `price` integer such as `14500`, `available` boolean, `addOns` array of maps with `name` and `price` | Drives browsing and customization. All prices use integer piastres. |
| `orders/{id}` | `customerUid` string, `customerName` string, `phone` string, `address` string, `items` array of maps, `total` integer, `status` string, `payment` string, `createdAt` and `updatedAt` timestamps | Stores an order with immutable item names, prices, options and quantities. The customer UID limits history reads. |

Checkout re-reads current menu data in a Firestore transaction. A stale option, price, or meal updates the cart for customer review. A successful transaction preserves its order ID when retried. Staff update only status and its timestamp. Firestore streams update active order views. The prototype calculates totals in Flutter and sends them to Firestore for the cash-on-delivery demonstration.

## Live presentation

1. Open the Android app on two devices or emulators against the same Firebase project. Sign in as staff on one and as a customer on the other. Show an invalid sign-in and explain where password resets are requested.
2. In the staff session, create a category and meal with an optional add-on. Show the meal in the customer menu. Edit its name or price and confirm the new value appears.
3. In the customer session, select an add-on, set quantity to two, and show the arithmetic in the cart. Enter fictional delivery details and place an order. Keep its tracking page visible.
4. In the staff session, open that order and advance it through Preparing, Out for delivery, and Delivered. Verify that the customer view updates while it stays open.
5. Reopen the customer app and confirm that the order persists. Sign in as the other customer and check that their history excludes the order. Show staff deletion with confirmation by deleting the demo meal, then the empty category.
6. Rehearse the stale-menu case by placing a meal in the cart, changing its price in the other session, and checking that checkout prompts for review. Record actual results and collect screenshots on the devices used for the demo.

## Android screenshots

The [screenshots folder](screenshots/) contains captures from Android running the app against the Firebase Emulator Suite. They use fictional accounts, menu items, and delivery details.

## Verification

| Check | Observed result |
| --- | --- |
| Static analysis and Dart tests | No analyzer issues. Three tests passed for EGP parsing, cart totals, and status transitions. |
| Firestore access | Sixteen emulator checks passed, including signed-out access denial, customer order isolation, role escalation denial, owner-filtered history, and staff-only sequential status updates. |
| Android account and menu testing | Registration, sign-in, and sign-out worked. Staff created, edited, and deleted a meal, and category deletion was rejected while a meal still belonged to it. |
| Android checkout and tracking | Checkout changed the total from EGP 312.00 to EGP 310.00 after a menu price change and waited for confirmation. Staff advanced the order to Delivered from one Android emulator while the customer’s open tracking screen updated on another. The delivered order stayed in history after closing and reopening the customer app. |
| Cloud deployment | The Android registration, Firestore rules, order-history index, and sample menu are deployed. Cloud email/password sign-in must be enabled in Firebase Console before the cloud demo. |

## AI-use declaration record

Record Codex (OpenAI) for requirements analysis, implementation planning, Flutter and Firebase code, tests, and draft project documentation. Retain the relevant conversation for the course declaration. Each student should record the review and testing they performed, explain the code and diagrams during the demo, and fill in their own name, ID, signature, and date on the course form.
