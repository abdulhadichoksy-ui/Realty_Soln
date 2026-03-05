# Realty Solutions Application - Page Documentation

This document provides a comprehensive list of all screens in the Realty Solutions application, detailing their purpose and key UI elements. It serves as a reference for UI development and design.

## 1. Core Application Flow & Authentication

### **Splash Screen**
*   **File:** `lib/presentation/screens/splash_screen.dart`
*   **Purpose:** The initial entry point of the app. Displays branding while the app initializes.
*   **UI Elements:**
    *   App Logo (`assets/images/logo.png`)
    *   "Realty Solutions" Text
    *   "Premium Property Management" Tagline
    *   Loading animation (fade/scale)

### **Auth Gate**
*   **File:** `lib/presentation/screens/auth_gate.dart`
*   **Purpose:** A logic-only widget that listens to authentication state.
*   **UI Elements:**
    *   `CircularProgressIndicator` (during connection state check)
    *   Redirects to `HomeScreen` or `LoginOrSignUpScreen`.

### **Login Screen**
*   **File:** `lib/presentation/screens/login_screen.dart`
*   **Purpose:** Allows users to authenticate using email and password.
*   **UI Elements:**
    *   App Logo & Branding
    *   "Welcome Back!" Header
    *   Email Input Field
    *   Password Input Field
    *   "Forgot Password?" Button
    *   "LOGIN" Button (Elevated)
    *   (Hidden/Commented) UAE Pass Login Button

### **Complete Profile Screen**
*   **File:** `lib/presentation/screens/complete_profile_screen.dart`
*   **Purpose:** Mandatory step for new users to select their primary role if not already assigned.
*   **UI Elements:**
    *   Header Text: "One Last Step"
    *   Role Selection Dropdown (Tenant, Landlord, Vendor, Agency)
    *   "SAVE & CONTINUE" Button

### **Home Screen**
*   **File:** `lib/presentation/screens/home_screen.dart`
*   **Purpose:** The router that directs authenticated users to their specific dashboard based on their role.
*   **UI Elements:**
    *   `CircularProgressIndicator` (while fetching user role)

---

## 2. Main Navigation Shell

### **Main Dashboard Shell**
*   **File:** `lib/presentation/screens/main_dashboard_shell.dart`
*   **Purpose:** The persistent container for the app, holding the bottom navigation bar and switching between main tabs.
*   **UI Elements:**
    *   **Bottom Navigation Bar:**
        *   **Home:** Icons.home_rounded (Leads to Role Dashboard)
        *   **Docs:** Icons.description_rounded (Leads to Documents Screen)
        *   **Report:** Icons.add_circle_rounded (Tenant Only - Leads to Report Issue)
        *   **Me:** Icons.person_rounded (Leads to Profile Screen)

---

## 3. Role-Specific Dashboards

### **Admin Dashboard**
*   **File:** `lib/presentation/screens/dashboards/admin_dashboard.dart`
*   **Purpose:** High-level overview and management controls for administrators.
*   **UI Elements:**
    *   **Profile Header:** Greeting and user image.
    *   **Stats Carousel:** Cards for Total Users, Open Tickets, Properties, Revenue MTD.
    *   **System Management List:**
        *   "Create User" (Navigates to `CreateUserScreen`)
        *   "User Management" (Navigates to `UserManagementScreen`)
        *   "Dispute Resolution" (Navigates to `DisputeResolutionScreen`)
        *   "Broadcast Notifications" (Navigates to `BroadcastNotificationsScreen`)

### **Landlord Dashboard**
*   **File:** `lib/presentation/screens/dashboards/landlord_dashboard.dart`
*   **Purpose:** Property and tenant management hub for landlords.
*   **UI Elements:**
    *   **Profile Header**
    *   **Stats Carousel:** Properties, Tenants, Open Tickets, Revenue YTD.
    *   **My Properties Section:**
        *   Horizontal list of property cards.
        *   "Add New Property" Button (Navigates to `AddPropertyScreen`).
    *   **Rent Renewals Tile:** Navigates to `RentRenewalScreen`.
    *   **Maintenance Tickets Section:** List of recent tickets (Navigates to `LandlordTicketDetailScreen`).

### **Tenant Dashboard**
*   **File:** `lib/presentation/screens/dashboards/tenant_dashboard.dart`
*   **Purpose:** Personal hub for tenants to manage their stay, payments, and issues.
*   **UI Elements:**
    *   **Profile Header**
    *   **Upcoming Schedule Carousel:** Displays scheduled maintenance (Navigates to `AppointmentDetailScreen`).
    *   **Payment Status Carousel:** Rent and Utility status (Navigates to `RentPaymentScreen`).
    *   **Recent Activity List:** History of payments, uploads, etc.

### **Vendor Dashboard**
*   **File:** `lib/presentation/screens/dashboards/vendor_dashboard.dart`
*   **Purpose:** Job management interface for service providers.
*   **UI Elements:**
    *   **Profile Header**
    *   **Job Stats Carousel:** New Jobs, In Progress, Completed.
    *   **My Active Jobs:** List of assigned jobs (Navigates to `JobCompletionScreen`).
    *   **My Submitted Bids:** List of bids placed.
    *   **New Bids:** List of available jobs to bid on (Navigates to `JobDetailScreen`).

---

## 4. Feature Screens (General)

### **Documents Screen**
*   **File:** `lib/presentation/screens/documents_screen.dart`
*   **Purpose:** A central repository for viewing and uploading documents.
*   **UI Elements:**
    *   **Tabs:** All, Contracts, IDs, Receipts.
    *   **Search Bar:** Filter documents by name.
    *   **Document List:** Cards with icon, name, date, and download button.
    *   **Upload Button:** Floating button to pick and upload files.

### **Profile Screen**
*   **File:** `lib/presentation/screens/profile_screen.dart`
*   **Purpose:** User settings and account management.
*   **UI Elements:**
    *   **User Info:** Avatar, Name, Email.
    *   **Profile Settings:** Edit Profile, Account Role, Activity History (Navigates to `HistoryScreen`).
    *   **Tenant Specific:** Pending Tickets (Navigates to `PendingTicketsScreen`).
    *   **General Settings:** Help & Support, Logout.

### **Notifications Screen**
*   **File:** `lib/presentation/screens/notifications_screen.dart`
*   **Purpose:** Displays system alerts and messages.
*   **UI Elements:**
    *   "Mark all as read" Action.
    *   List of notification cards (dismissible).
    *   Visual indicators for read/unread state.

### **History Screen**
*   **File:** `lib/presentation/screens/history_screen.dart`
*   **Purpose:** A chronological log of user activities.
*   **UI Elements:**
    *   **Filter Chips:** All, Payment, Maintenance, Document.
    *   **History List:** Tiles showing activity type, title, date, and amount (if applicable).

---

## 5. Feature Screens (Maintenance & Issues)

### **Report Issue Screen**
*   **File:** `lib/presentation/screens/report_issue_screen.dart`
*   **Purpose:** AI-powered video reporting tool for tenants.
*   **UI Elements:**
    *   **Camera Preview:** Full-screen live camera feed.
    *   **Record Button:** Animated pulsing button.
    *   **Video Preview:** Playback of recorded video.
    *   **AI Analysis Fields:** Title, Description, Category (Auto-filled).
    *   **Submit Button.**

### **Landlord Ticket Detail Screen**
*   **File:** `lib/presentation/screens/landlord_ticket_detail_screen.dart`
*   **Purpose:** Detailed view of a ticket for landlords to review and accept bids.
*   **UI Elements:**
    *   Ticket Title, Status, Category.
    *   Description text.
    *   **Media Gallery:** Photos and Videos.
    *   **Bids Section:** List of vendor bids with "Accept" buttons.

### **Pending Tickets Screen**
*   **File:** `lib/presentation/screens/pending_tickets_screen.dart`
*   **Purpose:** List of tickets submitted by the tenant that are awaiting action.
*   **UI Elements:**
    *   List of ticket cards with "Cancel" option.

### **Appointment Detail Screen**
*   **File:** `lib/presentation/screens/appointment_detail_screen.dart`
*   **Purpose:** View details of a scheduled maintenance appointment.
*   **UI Elements:**
    *   Ticket Title, Status Chips.
    *   Agreed Price Card.
    *   Description and Dates.
    *   Media Gallery.

---

## 6. Feature Screens (Vendor Specific)

### **Job Detail Screen**
*   **File:** `lib/presentation/screens/job_detail_screen.dart`
*   **Purpose:** Detailed view of a job opportunity for vendors to place bids.
*   **UI Elements:**
    *   Job Title, Category, Description.
    *   Media Gallery.
    *   "Place Bid" Button (Opens dialog for amount and notes).

### **Job Completion Screen**
*   **File:** `lib/presentation/screens/job_completion_screen.dart`
*   **Purpose:** Interface for vendors to mark a job as done and request payment.
*   **UI Elements:**
    *   Job Info Card.
    *   Original Issue Media.
    *   **Completion Photos:** Upload section (Camera/Gallery).
    *   **Completion Notes:** Text input.
    *   "Complete Job & Get Paid" Button.

---

## 7. Feature Screens (Property & Admin)

### **Add Property Screen**
*   **File:** `lib/presentation/screens/add_property_screen.dart`
*   **Purpose:** Form to register a new property.
*   **UI Elements:**
    *   Inputs: Property Name, Type, Unit Number.
    *   "SAVE PROPERTY" Button.
    *   Success Dialog with copyable Property ID.

### **Property Detail Screen**
*   **File:** `lib/presentation/screens/property_detail_screen.dart`
*   **Purpose:** View details of a specific property.
*   **UI Elements:**
    *   Property Info Card (Name, Type, Unit).
    *   Property ID Card (Copyable).
    *   "DELETE PROPERTY" Button.

### **Create User Screen**
*   **File:** `lib/presentation/screens/dashboards/create_user_screen.dart`
*   **Purpose:** Admin form to manually create users.
*   **UI Elements:**
    *   Inputs: Name, Email, Password.
    *   **Role Selector:** Cards for Admin, Landlord, Tenant, Vendor.
    *   **Tenant Specifics:** Landlord Email, Property ID inputs.
    *   "CREATE USER" Button.

### **User Management Screen**
*   **File:** `lib/presentation/screens/user_management_screen.dart`
*   **Purpose:** Admin list to manage existing users.
*   **UI Elements:**
    *   **Role Filter:** Chips for All, Tenant, Landlord, etc.
    *   **User List:** Cards showing user info and approval status.
    *   **Actions:** Approve, Change Role, Revoke, Delete.

### **Broadcast Notifications Screen**
*   **File:** `lib/presentation/screens/broadcast_notifications_screen.dart`
*   **Purpose:** Admin tool to send mass alerts.
*   **UI Elements:**
    *   **Audience Selection:** Radio buttons (All, Tenants, etc.).
    *   Inputs: Title, Message.
    *   Preview Card.
    *   "Send Notification" Button.
    *   Recent Broadcasts History.

### **Dispute Resolution Screen**
*   **File:** `lib/presentation/screens/dispute_resolution_screen.dart`
*   **Purpose:** Admin interface to handle flagged issues.
*   **UI Elements:**
    *   List of disputed tickets.
    *   Dispute Reason display.
    *   "Resolve Dispute" Button (Opens dialog for resolution notes).

---

## 8. Feature Screens (Financial & Operations)

### **Rent Payment Screen**
*   **File:** `lib/presentation/screens/rent_payment_screen.dart`
*   **Purpose:** Interface for tenants to pay rent.
*   **UI Elements:**
    *   **Amount Card:** Total Due, Due Date.
    *   Property Details Card.
    *   **Payment Methods:** Credit Card, Apple Pay.
    *   "PAY NOW" Button (Stripe integration).

### **Rent Renewal Screen**
*   **File:** `lib/presentation/screens/rent_renewal_screen.dart`
*   **Purpose:** Landlord tool to calculate and send rent renewal notices.
*   **UI Elements:**
    *   List of properties due for renewal.
    *   **Rent Comparison:** Current vs New Rent.
    *   **Increase Details:** RERA index based calculation.
    *   "Generate Renewal Notice" Button.

### **Handover Screen**
*   **File:** `lib/presentation/screens/handover_screen.dart`
*   **Purpose:** Documenting property condition during move-in/move-out.
*   **UI Elements:**
    *   Info Card.
    *   **Area Sections:** Living Room, Kitchen, etc., with photo upload (Camera/Gallery).
    *   Additional Notes Input.
    *   "Submit Handover" Button.
