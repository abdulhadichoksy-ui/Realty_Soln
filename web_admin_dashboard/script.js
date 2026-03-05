// Dashboard Logic
const overviewSection = document.getElementById('overview-section');
const renewalsSection = document.getElementById('renewals-section');
const usersSection = document.getElementById('users-section');
const propertiesSection = document.getElementById('properties-section');

// Navigation
document.querySelectorAll('.nav-link').forEach(link => {
    link.addEventListener('click', (e) => {
        e.preventDefault();
        const targetId = link.getAttribute('href').substring(1);

        // Update Active State
        document.querySelectorAll('.nav-link').forEach(l => l.classList.remove('active'));
        link.classList.add('active');

        // Show Section
        document.querySelectorAll('.section-content').forEach(s => s.classList.remove('active'));
        document.getElementById(`${targetId}-section`).classList.add('active');

        // Load Data if needed
        if (targetId === 'renewals') loadRenewals();
        if (targetId === 'users') loadUsers();
        if (targetId === 'properties') loadProperties();
        if (targetId === 'approvals') loadTenancyApprovals();
        if (targetId === 'disputes') loadDisputes();
        if (targetId === 'activity') loadActivityLogs();
        if (targetId === 'broadcast') loadBroadcastHistory();
    });
});

// Logout
document.getElementById('logoutBtn').addEventListener('click', async () => {
    await auth.signOut();
    window.location.href = 'index.html';
});

// Check Auth
auth.onAuthStateChanged(user => {
    if (!user) {
        window.location.href = 'index.html';
    } else {
        loadDashboardStats();
        loadOverviewActivity();
        loadPendingItems();
    }
});

// ---------------------------------------------------------
// ACTIVITY LOGGING HELPER
// ---------------------------------------------------------
async function logActivity(action, details, category, relatedEntityId = null) {
    try {
        const user = auth.currentUser;
        const performedBy = user ? user.uid : 'web-admin';
        const log = {
            action,
            details,
            category,
            performedBy,
            timestamp: firebase.firestore.FieldValue.serverTimestamp(),
            source: 'web_dashboard',
        };
        if (relatedEntityId) log.relatedEntityId = relatedEntityId;
        await db.collection('activity_logs').add(log);
    } catch (err) {
        console.error('logActivity failed:', err);
    }
}

// ---------------------------------------------------------
// OVERVIEW ACTIVITY FEED
// ---------------------------------------------------------
async function loadOverviewActivity() {
    const feed = document.getElementById('overview-activity-feed');
    if (!feed) return;
    feed.innerHTML = '<div class="text-center text-slate-400 py-6" style="font-size:0.8rem;">Loading activity...</div>';

    try {
        const snapshot = await db.collection('activity_logs')
            .orderBy('timestamp', 'desc')
            .limit(8)
            .get();

        if (snapshot.empty) {
            feed.innerHTML = '<div class="text-center text-slate-400 py-6" style="font-size:0.8rem;">No activity yet. Actions you take will appear here.</div>';
            return;
        }

        const categoryDot = (cat) => {
            const map = { User: 'user', Rent: 'rent', Dispute: 'dispute', Tenancy: 'tenancy', Broadcast: 'broadcast' };
            return map[cat] || 'default';
        };

        const timeAgo = (ts) => {
            if (!ts) return '';
            const diff = Math.floor((Date.now() - ts.seconds * 1000) / 1000);
            if (diff < 60) return `${diff}s ago`;
            if (diff < 3600) return `${Math.floor(diff / 60)}m ago`;
            if (diff < 86400) return `${Math.floor(diff / 3600)}h ago`;
            return new Date(ts.seconds * 1000).toLocaleDateString();
        };

        let feedHtml = '';
        snapshot.forEach(doc => {
            const d = doc.data();
            feedHtml += `
                <div class="feed-item">
                    <span class="feed-dot ${categoryDot(d.category)}"></span>
                    <div class="feed-content">
                        <div class="feed-action">${d.action || 'Action'}</div>
                        <div class="feed-details">${d.details || ''}</div>
                    </div>
                    <span class="feed-time">${timeAgo(d.timestamp)}</span>
                </div>`;
        });
        feed.innerHTML = feedHtml;

    } catch (err) {
        console.error('loadOverviewActivity error:', err);
        feed.innerHTML = '<div class="text-center text-slate-400 py-6" style="font-size:0.8rem;">Could not load activity.</div>';
    }
}

// ---------------------------------------------------------
// PENDING ITEMS WIDGET
// ---------------------------------------------------------
async function loadPendingItems() {
    const list = document.getElementById('pending-items-list');
    if (!list) return;

    try {
        const [disputesSnap, renewalsSnap, approvalsSnap] = await Promise.all([
            db.collection('concerns').where('status', '==', 'Open').get(),
            db.collection('renewalNotices').where('status', '==', 'requested').get(),
            db.collection('properties').where('isTenantLinkPending', '==', true).get(),
        ]);

        const items = [
            { label: 'Open Disputes', count: disputesSnap.size, icon: 'fa-gavel', color: '#ef4444', bg: '#fee2e2', section: 'disputes' },
            { label: 'Pending Renewals', count: renewalsSnap.size, icon: 'fa-file-contract', color: '#f59e0b', bg: '#fef3c7', section: 'renewals' },
            { label: 'Tenancy Approvals', count: approvalsSnap.size, icon: 'fa-user-check', color: '#8b5cf6', bg: '#f5f3ff', section: 'approvals' },
        ];

        let itemsHtml = '';
        items.forEach(item => {
            const urgent = item.count > 0;
            itemsHtml += `
                <button class="pending-item-row ${urgent ? 'urgent' : 'clear'}"
                        onclick="document.querySelector('[href=\\'#${item.section}\\']').click()">
                    <span class="pending-item-icon" style="background:${item.bg}; color:${item.color};">
                        <i class="fa-solid ${item.icon}"></i>
                    </span>
                    <span class="pending-item-label">${item.label}</span>
                    <span class="pending-item-badge" style="background:${urgent ? item.bg : '#f1f5f9'}; color:${urgent ? item.color : '#94a3b8'};">
                        ${item.count}
                    </span>
                </button>`;
        });
        list.innerHTML = itemsHtml;

    } catch (err) {
        console.error('loadPendingItems error:', err);
        list.innerHTML = '<div style="font-size:0.8rem; color:#94a3b8; text-align:center; padding:0.5rem 0;">Could not load.</div>';
    }
}

// Load Dashboard Stats
async function loadDashboardStats() {
    try {
        const usersSnapshot = await db.collection('users').get();
        const propertiesSnapshot = await db.collection('properties').get();
        const renewalsSnapshot = await db.collection('renewalNotices').where('status', '==', 'requested').get();

        // Open Tickets (using 'maintenance_tickets' collection)
        const ticketsSnapshot = await db.collection('maintenance_tickets').where('status', '!=', 'Closed').get();
        // Filter client-side if '!=' not supported or to be safe for "Open"/"In Progress"
        const openTickets = ticketsSnapshot.docs.filter(doc => {
            const status = doc.data().status;
            return status && status.toLowerCase() !== 'completed' && status.toLowerCase() !== 'closed';
        }).length;

        // Revenue MTD (using 'transactions' collection)
        const now = new Date();
        const firstDayOfMonth = new Date(now.getFullYear(), now.getMonth(), 1);
        const transactionsSnapshot = await db.collection('transactions')
            .where('createdAt', '>=', firstDayOfMonth)
            .where('status', '==', 'completed')
            .get();

        let revenue = 0;
        transactionsSnapshot.forEach(doc => {
            revenue += (doc.data().amount || 0);
        });

        document.getElementById('total-users').textContent = usersSnapshot.size;
        document.getElementById('total-properties').textContent = propertiesSnapshot.size;
        document.getElementById('pending-renewals').textContent = renewalsSnapshot.size;

        const openElem = document.getElementById('open-tickets');
        if (openElem) openElem.textContent = openTickets;

        const revElem = document.getElementById('revenue-mtd');
        if (revElem) revElem.textContent = 'AED ' + revenue.toLocaleString();

    } catch (error) {
        console.error("Error loading stats: ", error);
    }
}

// Load Renewals
async function loadRenewals() {
    const tableBody = document.getElementById('renewals-table-body');
    tableBody.innerHTML = '<tr><td colspan="5" class="text-center">Loading...</td></tr>';

    try {
        const snapshot = await db.collection('renewalNotices')
            .where('status', '==', 'requested')
            .get();

        let rowsHtml = '';
        snapshot.forEach(doc => {
            const data = doc.data();
            rowsHtml += `
                <tr>
                    <td>${data.propertyName || 'Property ID: ' + data.propertyId.substring(0, 8)}</td>
                    <td>${data.landlordEmail || 'Unknown'}</td>
                    <td>AED ${data.currentRent}</td>
                    <td>AED ${data.newRent} (+${data.increasePercent}%)</td>
                    <td>
                        <button onclick="approveRenewal('${doc.id}', '${data.propertyName}')" class="action-btn text-green-600 hover:bg-green-50">Approve</button>
                    </td>
                </tr>
            `;
        });
        tableBody.innerHTML = rowsHtml;

    } catch (error) {
        console.error("Error loading renewals: ", error);
        tableBody.innerHTML = '<tr><td colspan="5" class="text-center text-red-500">Error loading data. Check console.</td></tr>';
    }
}

// Approve Renewal Logic
async function approveRenewal(noticeId, propertyName) {
    const fee = prompt(`Enter Renewal Fee for ${propertyName}:`, "1000");
    if (fee === null) return;

    const renewalFee = parseFloat(fee);
    if (isNaN(renewalFee)) {
        alert("Invalid fee amount.");
        return;
    }

    const vat = renewalFee * 0.05;
    const total = renewalFee + vat;
    const adminId = auth.currentUser.uid;

    if (confirm(`Approve renewal with Total Fee: AED ${total} (inc. VAT)?`)) {
        try {
            await db.collection('renewalNotices').doc(noticeId).update({
                renewalFee: renewalFee,
                vatAmount: vat,
                totalFee: total,
                status: 'pending',
                approvedBy: adminId,
                approvedAt: firebase.firestore.FieldValue.serverTimestamp()
            });
            alert("Renewal Approved successfully!");
            await logActivity(
                'Renewal Approved',
                `Admin approved rent renewal for "${propertyName}" with total fee AED ${total}.`,
                'Rent',
                noticeId
            );
            loadRenewals();
            loadDashboardStats();
        } catch (error) {
            console.error("Error approving renewal:", error);
            alert("Failed to approve renewal.");
        }
    }
}

// Load Users
async function loadUsers() {
    const tableBody = document.getElementById('users-table-body');
    tableBody.innerHTML = '<tr><td colspan="5" class="text-center">Loading...</td></tr>';

    try {
        const snapshot = await db.collection('users').orderBy('createdAt', 'desc').limit(50).get();
        if (snapshot.empty) {
            tableBody.innerHTML = '<tr><td colspan="5" class="text-center">No users found.</td></tr>';
            return;
        }

        let rowsHtml = '';
        snapshot.forEach(doc => {
            const data = doc.data();
            rowsHtml += `
                <tr onclick="openUserDetails('${doc.id}')" class="cursor-pointer hover:bg-slate-50 transition-colors">
                    <td>
                        <div class="flex items-center gap-3">
                            <div class="user-avatar-sm">
                                ${data.fullName ? data.fullName.charAt(0).toUpperCase() : 'U'}
                            </div>
                            <div>
                                <div class="font-medium text-gray-900">${data.fullName || 'No Name'}</div>
                                <div class="text-xs text-gray-500">${data.email}</div>
                            </div>
                        </div>
                    </td>
                    <td><span class="px-2 py-1 rounded-full text-xs font-semibold ${data.role === 'Admin' || data.role === 'admin' ? 'bg-purple-100 text-purple-700' : 'bg-gray-100 text-gray-700'}">${data.role ? data.role.charAt(0).toUpperCase() + data.role.slice(1) : 'User'}</span></td>
                    <td>${data.phoneNumber || 'N/A'}</td>
                    <td>${data.createdAt ? new Date(data.createdAt.seconds * 1000).toLocaleDateString() : 'N/A'}</td>
                    <td onclick="event.stopPropagation()">
                        <button onclick="deleteUser('${doc.id}', '${data.fullName || 'User'}')" class="action-btn text-red-600 hover:bg-red-50" title="Delete User">
                            <i class="fa-solid fa-trash"></i>
                        </button>
                    </td>
                </tr>
            `;
        });
        tableBody.innerHTML = rowsHtml;

    } catch (error) {
        console.error("Error loading users: ", error);
        tableBody.innerHTML = '<tr><td colspan="5" class="text-center text-red-500">Error loading users.</td></tr>';
    }
}

// Load Properties
async function loadProperties() {
    const tableBody = document.getElementById('properties-table-body');
    tableBody.innerHTML = '<tr><td colspan="6" class="text-center">Loading...</td></tr>';

    try {
        const snapshot = await db.collection('properties').limit(20).get();

        if (snapshot.empty) {
            tableBody.innerHTML = '<tr><td colspan="6" class="text-center">No properties found.</td></tr>';
            return;
        }

        let rowsHtml = '';
        const landlordCache = {};
        for (const doc of snapshot.docs) {
            const data = doc.data();
            const price = data.rentAmount || data.price || 0;
            const currency = data.rentAmount ? 'AED/yr' : 'AED';

            // Fetch Landlord Email
            let landlordEmail = 'N/A';
            if (data.landlordId) {
                if (landlordCache[data.landlordId]) {
                    landlordEmail = landlordCache[data.landlordId];
                } else {
                    try {
                        const userDoc = await db.collection('users').doc(data.landlordId).get();
                        if (userDoc.exists) {
                            landlordEmail = userDoc.data().email || 'No Email';
                            landlordCache[data.landlordId] = landlordEmail;
                        }
                    } catch (e) {
                        console.error("Error fetching landlord:", e);
                    }
                }
            }

            rowsHtml += `
                <tr>
                    <td>
                        <div class="font-medium text-gray-900">${data.name || 'Property'}</div>
                        <div class="text-xs text-gray-500">${doc.id.substring(0, 8)}</div>
                    </td>
                    <td><span class="text-sm text-gray-600">${landlordEmail}</span></td>
                    <td>${data.type || 'N/A'} - ${data.bedrooms || 0}BR</td>
                    <td>${data.city || data.location || 'Unknown'}</td>
                    <td><span class="px-2 py-1 rounded-full text-xs font-semibold ${data.status === 'occupied' ? 'bg-green-100 text-green-700' : 'bg-yellow-100 text-yellow-700'}">${data.status || 'Available'}</span></td>
                    <td>AED ${price.toLocaleString()}</td>
                </tr>
            `;
        }
        tableBody.innerHTML = rowsHtml;

    } catch (error) {
        console.error("Error loading properties: ", error);
        tableBody.innerHTML = '<tr><td colspan="6" class="text-center text-red-500">Error loading properties.</td></tr>';
    }
}

// Load Tenancy Approvals
async function loadTenancyApprovals() {
    const tableBody = document.getElementById('approvals-table-body');
    tableBody.innerHTML = '<tr><td colspan="5" class="text-center">Loading...</td></tr>';

    try {
        const snapshot = await db.collection('properties')
            .where('isTenantLinkPending', '==', true)
            .get();

        tableBody.innerHTML = '';

        if (snapshot.empty) {
            tableBody.innerHTML = '<tr><td colspan="5" class="text-center">No pending tenancy approvals.</td></tr>';
            return;
        }

        let rowsHtml = '';
        for (const doc of snapshot.docs) {
            const data = doc.data();
            let tenantName = 'Loading...';

            if (data.pendingTenantId) {
                const userDoc = await db.collection('users').doc(data.pendingTenantId).get();
                if (userDoc.exists) tenantName = userDoc.data().fullName || 'Unknown';
            }

            rowsHtml += `
                <tr>
                    <td>
                        <div class="font-medium text-gray-900">${data.name || 'Property'}</div>
                        <div class="text-xs text-gray-500">${data.city || ''}</div>
                    </td>
                    <td>${tenantName}</td>
                    <td>${data.tenancyRequestedAt ? new Date(data.tenancyRequestedAt.seconds * 1000).toLocaleDateString() : 'N/A'}</td>
                    <td>
                        ${data.tenancyContractUrl ? `<a href="${data.tenancyContractUrl}" target="_blank" class="text-blue-600 hover:text-blue-800">View Contract</a>` : 'No Contract'}
                    </td>
                    <td>
                        <div class="flex gap-2">
                            <button onclick="processTenancy('${doc.id}', '${data.pendingTenantId}', true)" class="action-btn text-green-600 hover:bg-green-50">Approve</button>
                            <button onclick="processTenancy('${doc.id}', null, false)" class="action-btn text-red-600 hover:bg-red-50">Reject</button>
                        </div>
                    </td>
                </tr>
            `;
        }
        tableBody.innerHTML = rowsHtml;

    } catch (error) {
        console.error("Error loading approvals: ", error);
        tableBody.innerHTML = '<tr><td colspan="5" class="text-center text-red-500">Error loading approvals.</td></tr>';
    }
}

async function processTenancy(propertyId, tenantId, isApproved) {
    if (!confirm(`Are you sure you want to ${isApproved ? 'approve' : 'reject'} this tenancy?`)) return;

    try {
        if (isApproved) {
            await db.collection('properties').doc(propertyId).update({
                tenantId: tenantId,
                status: 'occupied',
                isTenantLinkPending: false,
                pendingTenantId: firebase.firestore.FieldValue.delete(),
                tenancyApprovedAt: firebase.firestore.FieldValue.serverTimestamp()
            });
            // Update User too
            await db.collection('users').doc(tenantId).update({
                tenantPropertyId: propertyId,
                role: 'tenant'
            });
        } else {
            await db.collection('properties').doc(propertyId).update({
                isTenantLinkPending: false,
                pendingTenantId: firebase.firestore.FieldValue.delete(),
                tenancyContractUrl: firebase.firestore.FieldValue.delete()
            });
        }
        alert(`Tenancy ${isApproved ? 'Approved' : 'Rejected'}`);
        await logActivity(
            `Tenancy ${isApproved ? 'Approved' : 'Rejected'}`,
            `Admin ${isApproved ? 'approved' : 'rejected'} tenancy link for property ${propertyId}.`,
            'Tenancy',
            propertyId
        );
        loadTenancyApprovals();
    } catch (error) {
        console.error("Error processing tenancy:", error);
        alert("Error processing request.");
    }
}

// Load Disputes
async function loadDisputes() {
    const tableBody = document.getElementById('disputes-table-body');
    tableBody.innerHTML = '<tr><td colspan="5" class="text-center">Loading...</td></tr>';

    try {
        const snapshot = await db.collection('concerns')
            .where('status', '==', 'Open')
            .get();

        tableBody.innerHTML = '';

        if (snapshot.empty) {
            tableBody.innerHTML = '<tr><td colspan="5" class="text-center">No open disputes.</td></tr>';
            return;
        }

        let rowsHtml = '';
        snapshot.forEach(doc => {
            const data = doc.data();
            rowsHtml += `
                <tr>
                    <td>
                        <div class="font-medium text-gray-900">${data.entityType || 'Issue'}</div>
                        <div class="text-xs text-gray-500 truncate max-w-xs" title="${data.description}">${data.description || ''}</div>
                    </td>
                    <td>${data.raisedBy || 'Unknown'}</td>
                    <td>${data.createdAt ? new Date(data.createdAt.seconds * 1000).toLocaleDateString() : 'N/A'}</td>
                    <td><span class="px-2 py-1 rounded-full text-xs font-semibold bg-red-100 text-red-700">Open</span></td>
                    <td>
                        <button onclick="resolveDispute('${doc.id}')" class="action-btn text-blue-600 hover:bg-blue-50">Resolve</button>
                    </td>
                </tr>
            `;
        });
        tableBody.innerHTML = rowsHtml;

    } catch (error) {
        console.error("Error loading disputes: ", error);
        tableBody.innerHTML = '<tr><td colspan="5" class="text-center text-red-500">Error loading disputes.</td></tr>';
    }
}

async function resolveDispute(docId) {
    const notes = prompt("Enter resolution notes:");
    if (!notes) return;

    try {
        await db.collection('concerns').doc(docId).update({
            status: 'Resolved',
            resolutionNotes: notes,
            resolvedBy: auth.currentUser.uid,
            resolvedAt: firebase.firestore.FieldValue.serverTimestamp()
        });
        alert("Dispute Resolved");
        await logActivity(
            'Dispute Resolved',
            `Admin resolved dispute (ID: ${docId}). Notes: ${notes}`,
            'Dispute',
            docId
        );
        loadDisputes();
    } catch (error) {
        console.error("Error resolving dispute:", error);
    }
}

// Load Activity Logs
async function loadActivityLogs() {
    const tableBody = document.getElementById('activity-table-body');
    tableBody.innerHTML = '<tr><td colspan="4" class="text-center">Loading...</td></tr>';

    try {
        // Assuming there's a loose collection or we might need to query specific logs
        // Based on Flutter app, it uses LoggingService.getActivityLogs() which likely queries 'activityLogs' or similar
        // Let's guess 'activityLogs' collection based on the service name
        const snapshot = await db.collection('activity_logs') // or 'logs' - checking service file might verify this
            .orderBy('timestamp', 'desc')
            .limit(20)
            .get();

        let logsHtml = '';
        snapshot.forEach(doc => {
            const data = doc.data();
            logsHtml += `
                <tr>
                    <td class="font-medium">${data.action || 'Action'}</td>
                    <td class="text-sm text-gray-600">${data.details || ''}</td>
                    <td>${data.performedBy || 'System'}</td>
                    <td>${data.timestamp ? new Date(data.timestamp.seconds * 1000).toLocaleString() : 'N/A'}</td>
                </tr>
            `;
        });
        if (snapshot.empty) {
            tableBody.innerHTML = '<tr><td colspan="4" class="text-center text-slate-400">No recent activity.</td></tr>';
            return;
        }

        tableBody.innerHTML = logsHtml;

    } catch (error) {
        // Fallback if collection name is different - commonly users name it 'logs' or 'audit'
        console.error("Error loading logs: ", error);
        // Try 'logs' as fallback
        if (error.code === 'permission-denied' || error.message.includes('not found')) {
            // handle gracefully
        }
        tableBody.innerHTML = '<tr><td colspan="4" class="text-center text-red-500">Error loading logs.</td></tr>';
    }
}

// ---------------------------------------------------------
// BROADCAST NOTIFICATIONS LOGIC
// ---------------------------------------------------------

// Load Broadcast History
async function loadBroadcastHistory() {
    const tableBody = document.getElementById('broadcast-table-body');
    tableBody.innerHTML = '<tr><td colspan="4" class="text-center">Loading...</td></tr>';

    try {
        const snapshot = await db.collection('notifications')
            .where('type', '==', 'broadcast')
            .orderBy('sentAt', 'desc')
            .limit(10)
            .get();

        let historyHtml = '';
        snapshot.forEach(doc => {
            const data = doc.data();
            historyHtml += `
                <tr>
                    <td class="font-medium">${data.title || 'No Title'}</td>
                    <td><span class="px-2 py-1 rounded-full text-xs font-semibold bg-blue-100 text-blue-700 uppercase">${data.audience || 'All'}</span></td>
                    <td>${data.sentAt ? new Date(data.sentAt.seconds * 1000).toLocaleString() : 'N/A'}</td>
                    <td>${data.recipientCount || 0}</td>
                </tr>
            `;
        });
        if (snapshot.empty) {
            tableBody.innerHTML = '<tr><td colspan="4" class="text-center text-slate-400">No broadcast history.</td></tr>';
            return;
        }

        tableBody.innerHTML = historyHtml;

    } catch (error) {
        console.error("Error loading broadcasts: ", error);
        tableBody.innerHTML = '<tr><td colspan="4" class="text-center text-red-500">Error loading history. Check console.</td></tr>';
    }
}

// Send Broadcast
document.getElementById('broadcastForm').addEventListener('submit', async (e) => {
    e.preventDefault();

    const submitBtn = e.target.querySelector('button[type="submit"]');
    const originalText = submitBtn.innerText;
    submitBtn.innerText = 'Sending...';
    submitBtn.disabled = true;

    const title = document.getElementById('broadcastTitle').value;
    const message = document.getElementById('broadcastMessage').value;
    const audience = document.getElementById('broadcastAudience').value;

    try {
        // 1. Create Notification Document
        const notificationData = {
            type: 'broadcast',
            title: title,
            message: message,
            audience: audience,
            sentAt: firebase.firestore.FieldValue.serverTimestamp(),
            recipientCount: 0 // Will be updated by Cloud Function
        };

        const docRef = await db.collection('notifications').add(notificationData);

        // 2. Call Cloud Function to send FCM
        const idToken = await auth.currentUser.getIdToken();
        const sendBroadcastFn = functions.httpsCallable('sendBroadcastNotification');
        const result = await sendBroadcastFn({
            broadcastId: docRef.id,
            title: title,
            message: message,
            audience: audience,
            idToken: idToken
        });

        // Update Firestore doc with the actual recipient count returned by the function
        const recipientCount = result.data.recipientCount || 0;
        await docRef.update({ recipientCount: recipientCount });

        alert(`Broadcast sent successfully! Recipients: ${recipientCount}`);
        await logActivity(
            'Broadcast Notification Sent',
            `Admin sent broadcast "${title}" to audience: ${audience}. Recipients: ${recipientCount}.`,
            'Broadcast',
            docRef.id
        );
        document.getElementById('broadcastForm').reset();
        loadBroadcastHistory();

    } catch (error) {
        console.error("Error sending broadcast:", error);
        alert(`Error: ${error.message}`);
    } finally {
        submitBtn.innerText = originalText;
        submitBtn.disabled = false;
    }
});


// User Modal Logic
const createUserModal = document.getElementById('createUserModal');
const createUserForm = document.getElementById('createUserForm');
const newUserRole = document.getElementById('newUserRole');

function openCreateUserModal() {
    createUserModal.classList.remove('hidden');
}

function closeCreateUserModal() {
    createUserModal.classList.add('hidden');
    createUserForm.reset();
    toggleRoleFields();
}

newUserRole.addEventListener('change', toggleRoleFields);

function toggleRoleFields() {
    const role = newUserRole.value;
    document.getElementById('tenantFields').classList.add('hidden');
    document.getElementById('vendorFields').classList.add('hidden');

    if (role === 'Tenant') {
        document.getElementById('tenantFields').classList.remove('hidden');
    } else if (role === 'Vendor') {
        document.getElementById('vendorFields').classList.remove('hidden');
    }
}

// Create User
createUserForm.addEventListener('submit', async (e) => {
    e.preventDefault();

    const submitBtn = createUserForm.querySelector('button[type="submit"]');
    const originalText = submitBtn.innerText;
    submitBtn.innerText = 'Creating...';
    submitBtn.disabled = true;

    const data = {
        fullName: document.getElementById('newUserName').value,
        email: document.getElementById('newUserEmail').value,
        password: document.getElementById('newUserPassword').value,
        role: document.getElementById('newUserRole').value,
        // Optional based on role
        landlordEmail: document.getElementById('tenantLandlordEmail').value || null,
        vendorType: document.getElementById('vendorType').value || null,
        specialization: document.getElementById('vendorSpecialization').value || null,
    };

    try {
        // Manually pass idToken to satisfy backend authentication helper
        const idToken = await auth.currentUser.getIdToken();
        data.idToken = idToken;

        const createUserFn = functions.httpsCallable('createUser');
        const result = await createUserFn(data);

        if (result.data.status === 'success') {
            alert('User created successfully!');
            closeCreateUserModal();
            loadUsers();
            loadDashboardStats();
        }
    } catch (error) {
        console.error("Error creating user:", error);
        alert(`Error: ${error.message}`);
    } finally {
        submitBtn.innerText = originalText;
        submitBtn.disabled = false;
    }
});

// Delete User
async function deleteUser(uid, name, email) {
    if (email === 'admin@gmail.com' || name === 'Super Admin') {
        alert("This Super Admin account cannot be deleted.");
        return;
    }

    if (!confirm(`Are you sure you want to delete user "${name}"? This action cannot be undone.`)) return;

    try {
        const idToken = await auth.currentUser.getIdToken();
        const deleteUserFn = functions.httpsCallable('deleteUser');
        await deleteUserFn({ uid: uid, idToken: idToken });
        alert('User deleted successfully.');
        await logActivity(
            'User Deleted',
            `Admin deleted user "${name}" (UID: ${uid}).`,
            'User',
            uid
        );
        loadUsers();
        loadDashboardStats();
    } catch (error) {
        console.error("Error deleting user:", error);
        alert(`Error: ${error.message}`);
    }
}

// Initial Load
document.addEventListener('DOMContentLoaded', () => {
    // Initial data load happens after auth check
});


// ---------------------------------------------------------
// USER DETAILS VIEW LOGIC
// ---------------------------------------------------------

let currentUserId = null;
let currentUserData = null;

async function openUserDetails(userId) {
    currentUserId = userId;

    // Switch View
    // Switch View
    // Hide all sections first
    document.querySelectorAll('.section-content').forEach(s => {
        s.classList.remove('active');
    });

    document.getElementById('user-details-section').classList.add('active');

    // Load Data
    await loadUserProfile(userId);

    // Load Default Tab
    if (currentUserData.role === 'admin' || currentUserData.role === 'Admin') {
        switchTab('activity');
    } else {
        switchTab('documents');
    }
}

function closeUserDetails() {
    currentUserId = null;
    currentUserData = null;
    document.getElementById('user-details-section').classList.remove('active');

    // Show Users Section
    document.getElementById('users-section').classList.add('active');
    document.getElementById('users-section').classList.remove('hidden');
}


async function loadUserProfile(userId) {
    try {
        const doc = await db.collection('users').doc(userId).get();
        if (!doc.exists) {
            alert("User not found!");
            closeUserDetails();
            return;
        }

        const data = doc.data();
        currentUserData = data;

        // Validation check
        if (!currentUserId) {
            alert("No user context! Please open from a user detail view.");
            return;
        }

        // Populate Profile Card
        document.getElementById('detail-user-name').innerText = data.fullName || 'Unknown';
        document.getElementById('detail-user-email').innerText = data.email || 'N/A';
        document.getElementById('detail-user-phone').innerText = data.phoneNumber || 'N/A';

        const joinedDate = data.createdAt ? new Date(data.createdAt.seconds * 1000).toLocaleDateString() : 'N/A';
        document.getElementById('detail-user-joined').innerText = `Joined ${joinedDate}`;

        document.getElementById('detail-user-avatar').innerText = data.fullName ? data.fullName[0].toUpperCase() : 'U';

        document.getElementById('detail-user-role').innerText = data.role || 'User';

        const statusEl = document.getElementById('detail-user-status');
        const approveBtn = document.getElementById('approve-user-btn');
        const deleteBtn = document.getElementById('delete-user-btn'); // Need to ensure this ID exists or add it

        // PROTECT SUPER ADMIN
        if (data.email === 'admin@gmail.com') {
            statusEl.innerText = 'Super Admin';
            statusEl.className = 'px-3 py-1 rounded-full text-xs font-semibold bg-purple-100 text-purple-700 uppercase';

            // Hide Actions
            if (approveBtn) approveBtn.classList.add('hidden');
            if (deleteBtn) deleteBtn.classList.add('hidden');

            // Alternatively, show a protected badge
            // document.getElementById('admin-actions-container').innerHTML = '<span class="text-slate-400 text-sm"><i class="fa-solid fa-shield-halved"></i> Protected Account</span>';

        } else {
            // Show Actions
            if (approveBtn) approveBtn.classList.remove('hidden');
            if (deleteBtn) deleteBtn.classList.remove('hidden');

            if (data.isApproved) {
                statusEl.innerText = 'Active';
                statusEl.className = 'px-3 py-1 rounded-full text-xs font-semibold bg-green-100 text-green-700 uppercase';
                approveBtn.innerHTML = '<i class="fa-solid fa-ban"></i> Revoke Access';
                approveBtn.className = 'btn-primary bg-orange-100 text-orange-700 hover:bg-orange-200 w-full mb-2'; // Reset classes and add specific ones
                // Note: The classes in original code were accumulating. Let's reset them.
            } else {
                statusEl.innerText = 'Pending';
                statusEl.className = 'px-3 py-1 rounded-full text-xs font-semibold bg-orange-100 text-orange-700 uppercase';
                approveBtn.innerHTML = '<i class="fa-solid fa-check-circle"></i> Approve User';
                approveBtn.className = 'btn-primary bg-green-100 text-green-700 hover:bg-green-200 w-full mb-2';
            }
        }

        // Hide tabs based on role
        const docBtn = document.getElementById('tab-btn-documents');
        const propBtn = document.getElementById('tab-btn-properties');
        const roleNorm = (data.role || '').toLowerCase();

        if (roleNorm === 'admin') {
            if (docBtn) docBtn.classList.add('hidden');
            if (propBtn) propBtn.classList.add('hidden');
        } else if (roleNorm === 'vendor') {
            if (docBtn) docBtn.classList.remove('hidden');
            if (propBtn) propBtn.classList.add('hidden'); // Vendors have no linked properties
        } else {
            if (docBtn) docBtn.classList.remove('hidden');
            if (propBtn) propBtn.classList.remove('hidden');
        }

    } catch (error) {
        console.error("Error loading profile:", error);
    }
}

async function toggleUserStatus() {
    if (!currentUserId || !currentUserData) return;

    const newStatus = !currentUserData.isApproved;
    const action = newStatus ? 'Approve' : 'Revoke';

    if (!confirm(`${action} access for ${currentUserData.fullName}?`)) return;

    try {
        await db.collection('users').doc(currentUserId).update({
            isApproved: newStatus
        });

        await logActivity(
            newStatus ? 'User Approved' : 'User Access Revoked',
            `Admin ${newStatus ? 'approved' : 'revoked'} access for ${currentUserData.fullName} (${currentUserData.email}).`,
            'User',
            currentUserId
        );

        // Refresh local data
        await loadUserProfile(currentUserId);

        // Refresh users table list in background
        loadUsers();

    } catch (error) {
        console.error("Error updating status:", error);
        alert("Failed to update status.");
    }
}

// Tabs Logic
function switchTab(tabName) {
    // Buttons
    document.querySelectorAll('.tab-btn').forEach(btn => btn.classList.remove('active'));
    document.getElementById(`tab-btn-${tabName}`).classList.add('active');

    // Content
    document.querySelectorAll('.tab-content').forEach(content => content.classList.add('hidden'));
    document.querySelectorAll('.tab-content').forEach(content => content.classList.remove('active')); // Safety

    const activeContent = document.getElementById(`tab-content-${tabName}`);
    activeContent.classList.remove('hidden');
    activeContent.classList.add('active');

    // Load Data
    if (tabName === 'documents') loadUserDocuments(currentUserId);
    if (tabName === 'properties') loadUserProperties(currentUserId);
    if (tabName === 'activity') loadUserActivity(currentUserId);
}

// ---------------------------------------------------------
// DATA LOADING
// ---------------------------------------------------------

async function loadUserDocuments(userId) {
    const list = document.getElementById('documents-list');
    list.innerHTML = '<div class="text-center text-slate-400 py-10">Loading docs...</div>';

    try {
        // Query logic based on role (Tenant vs Landlord) - typically documents are stored with role-specific fields
        // or just 'userId' if simplified. Based on Flutter app:
        // getDocumentsForUser(userId, role) queries where 'tenantId' == userId OR 'landlordId' == userId etc.

        // Let's try a broad query for now checking all fields as fallback or specific based on role
        let query = db.collection('documents');

        if (currentUserData.role === 'Landlord') {
            query = query.where('landlordId', '==', userId);
        } else if (currentUserData.role === 'Vendor') {
            query = query.where('vendorId', '==', userId);
        } else {
            query = query.where('tenantId', '==', userId);
        }

        const snapshot = await query.get();

        let listHtml = '';
        snapshot.forEach(doc => {
            const data = doc.data();
            const iconClass = 'fa-file-alt'; // Default

            // Handle undefined or missing URL (Flutter app uses 'fileUrl' field)
            const viewButton = data.fileUrl ?
                `<a href="${data.fileUrl}" target="_blank" class="action-btn text-blue-600 hover:bg-blue-50">
                    <i class="fa-solid fa-download"></i> View
                </a>` :
                `<span class="action-btn text-slate-400 cursor-not-allowed" title="No URL available">
                    <i class="fa-solid fa-ban"></i> No URL
                </span>`;

            listHtml += `
                <div class="list-item-card">
                    <div class="flex items-center">
                        <div class="icon-box doc">
                            <i class="fa-solid ${iconClass}"></i>
                        </div>
                        <div>
                            <div class="font-medium text-slate-900">${data.name || 'Document'}</div>
                            <div class="text-xs text-slate-500">${data.category || 'General'} • ${data.uploadDate ? new Date(data.uploadDate.seconds * 1000).toLocaleDateString() : ''}</div>
                        </div>
                    </div>
                    ${viewButton}
                </div>
            `;
        });
        if (snapshot.empty) {
            list.innerHTML = '<div class="text-center text-slate-400 py-10">No documents found.</div>';
            return;
        }

        list.innerHTML = listHtml;

    } catch (error) {
        console.error("Error loading docs:", error);
        list.innerHTML = '<div class="text-center text-red-500 py-10">Error loading documents.</div>';
    }
}

async function loadUserProperties(userId) {
    const list = document.getElementById('user-properties-list');
    list.innerHTML = '<div class="text-center text-slate-400 py-10">Loading properties...</div>';

    try {
        let query = db.collection('properties');

        // If Landlord, show owned. If Tenant, show rented.
        if (currentUserData.role === 'Landlord') {
            query = query.where('landlordId', '==', userId);
        } else {
            // Simplify for tenants: show properties where they are the current tenant
            query = query.where('tenantId', '==', userId);
        }

        const snapshot = await query.get();

        let propertiesHtml = '';
        snapshot.forEach(doc => {
            const propData = doc.data();
            propertiesHtml += `
                <div class="list-item-card cursor-pointer hover:shadow-md transition-shadow" onclick="openPropertyDetails('${doc.id}')">
                    <div class="flex items-center">
                        <div class="icon-box prop">
                            <i class="fa-solid fa-building"></i>
                        </div>
                        <div>
                            <div class="font-semibold text-slate-800">${propData.name || 'Unnamed Property'}</div>
                            <div class="text-xs text-slate-500">${propData.unitNumber ? 'Unit ' + propData.unitNumber + ', ' : ''}${propData.city || 'Dubai'}</div>
                        </div>
                    </div>
                    <i class="fa-solid fa-chevron-right text-slate-300"></i>
                </div>
            `;
        });
        if (snapshot.empty) {
            list.innerHTML = '<div class="text-center text-slate-400 py-10">No properties linked.</div>';
            return;
        }

        list.innerHTML = propertiesHtml;

    } catch (error) {
        console.error("Error loading properties:", error);
        list.innerHTML = '<div class="text-center text-red-500 py-10">Error loading properties.</div>';
    }
}

async function loadUserActivity(userId) {
    const tableBody = document.getElementById('user-activity-table-body');
    tableBody.innerHTML = '<tr><td colspan="2" class="text-center p-4">Loading...</td></tr>';

    try {
        // Query logs where performedBy == userId OR relatedEntityId == userId
        // Note: Firestore OR queries are limited. Let's just check 'performedBy' for now.
        const snapshot = await db.collection('activity_logs')
            .where('performedBy', '==', userId)
            .orderBy('timestamp', 'desc')
            .limit(10)
            .get();

        let activityHtml = '';
        snapshot.forEach(doc => {
            const data = doc.data();
            activityHtml += `
                 <tr class="border-b border-slate-100 last:border-0 hover:bg-slate-50">
                     <td class="p-4">
                        <div class="font-medium text-slate-800">${data.action}</div>
                        <div class="text-xs text-slate-500">${data.details}</div>
                     </td>
                     <td class="p-4 text-xs text-slate-400 whitespace-nowrap">
                        ${data.timestamp ? new Date(data.timestamp.seconds * 1000).toLocaleString() : ''}
                     </td>
                 </tr>
             `;
        });
        if (snapshot.empty) {
            tableBody.innerHTML = '<tr><td colspan="2" class="text-center p-4 text-slate-400">No recent activity.</td></tr>';
            return;
        }

        tableBody.innerHTML = activityHtml;

    } catch (error) {
        console.error("Error user activity:", error);
        tableBody.innerHTML = '<tr><td colspan="2" class="text-center p-4 text-red-400">Error loading activity.</td></tr>';
    }
}



// ---------------------------------------------------------
// PROPERTY MODAL LOGIC
// ---------------------------------------------------------

const addPropertyModal = document.getElementById('addPropertyModal');
const addPropertyForm = document.getElementById('addPropertyForm');

async function openAddPropertyModal(fromUserDetails = false) {
    addPropertyModal.classList.remove('hidden');

    // Safety check for user details context
    if (fromUserDetails && !currentUserId) {
        // This might happen if called from main props section (which we removed)
        // or if UI is in a weird state. Reset to default.
        fromUserDetails = false;
    }

    const title = document.getElementById('propertyModalTitle');
    const tenantSection = document.getElementById('tenantPropertyLinkSection');
    const landlordSection = document.getElementById('landlordPropertyCreateSection');

    // Reset Sections
    tenantSection.classList.add('hidden');
    landlordSection.classList.add('hidden');

    if (fromUserDetails && currentUserData) {
        if (currentUserData.role === 'Tenant') {
            title.innerText = `Link Property to ${currentUserData.fullName}`;
            tenantSection.classList.remove('hidden');
            await loadAvailableProperties();
        } else if (currentUserData.role === 'Landlord') {
            title.innerText = `Add Property for ${currentUserData.fullName}`;
            landlordSection.classList.remove('hidden');
        }
    } else {
        title.innerText = 'Add New Property';
        landlordSection.classList.remove('hidden');
    }
}

function closeAddPropertyModal() {
    addPropertyModal.classList.add('hidden');
    addPropertyForm.reset();
}

async function loadAvailableProperties() {
    const select = document.getElementById('linkPropertySelect');
    select.innerHTML = '<option value="">Loading properties...</option>';

    try {
        const snapshot = await db.collection('properties')
            .where('status', '==', 'Available')
            .get();

        let optionsHtml = '<option value="">-- Select Property --</option>';
        snapshot.forEach(doc => {
            const data = doc.data();
            optionsHtml += `<option value="${doc.id}">${data.name || 'Property'} (${data.city || 'Unknown'})</option>`;
        });
        select.innerHTML = optionsHtml;
    } catch (err) {
        console.error("Error loading available properties:", err);
        select.innerHTML = '<option value="">Error loading properties</option>';
    }
}

addPropertyForm.addEventListener('submit', async (e) => {
    e.preventDefault();

    const saveBtn = document.getElementById('savePropertyBtn');
    const originalText = saveBtn.innerText;
    saveBtn.innerText = 'Saving...';
    saveBtn.disabled = true;

    try {
        const isTenantLink = !document.getElementById('tenantPropertyLinkSection').classList.contains('hidden');

        if (isTenantLink) {
            // Link existing property to tenant
            const propertyId = document.getElementById('linkPropertySelect').value;
            if (!propertyId) throw new Error("Please select a property.");

            await db.collection('properties').doc(propertyId).update({
                tenantId: currentUserId,
                status: 'occupied',
                isTenantLinkPending: false // Clear if it was pending
            });

            await db.collection('users').doc(currentUserId).update({
                tenantPropertyId: propertyId
            });

            await logActivity(
                'Property Linked',
                `Linked property ${propertyId} to tenant ${currentUserData.fullName}.`,
                'Tenancy',
                propertyId
            );

            alert("Property linked successfully!");
        } else {
            // Create new property
            const propertyData = {
                name: document.getElementById('propName').value,
                type: document.getElementById('propType').value,
                unitNumber: document.getElementById('propUnitNumber').value,
                bedrooms: parseInt(document.getElementById('propBeds').value) || 0,
                bathrooms: parseInt(document.getElementById('propBaths').value) || 0,
                area: document.getElementById('propArea').value,
                floorNumber: document.getElementById('propFloorNumber').value || '',
                streetName: document.getElementById('propStreetName').value,
                city: document.getElementById('propCity').value || 'Dubai',
                locationCoordinates: document.getElementById('propLocation').value || '',
                rentAmount: parseFloat(document.getElementById('propRent').value) || 0,
                status: 'Available',
                createdAt: firebase.firestore.FieldValue.serverTimestamp()
            };

            // If we are in user details, this is for a specific landlord
            if (currentUserData && currentUserData.role === 'Landlord') {
                propertyData.landlordId = currentUserId;
            }

            const docRef = await db.collection('properties').add(propertyData);

            await logActivity(
                'Property Created',
                `Created new property "${propertyData.name}"${propertyData.landlordId ? ` for landlord ${currentUserData.fullName}` : ''}.`,
                'Property',
                docRef.id
            );

            alert("Property created successfully!");
        }

        closeAddPropertyModal();
        if (currentUserId) {
            loadUserProperties(currentUserId);
        }
        loadProperties(); // Refresh main list
        loadDashboardStats();

    } catch (err) {
        console.error("Error saving property:", err);
        alert(`Error: ${err.message}`);
    } finally {
        saveBtn.innerText = originalText;
        saveBtn.disabled = false;
    }
});
// Property Details Functions
async function openPropertyDetails(propertyId) {
    try {
        const doc = await db.collection('properties').doc(propertyId).get();
        if (!doc.exists) {
            alert("Property not found.");
            return;
        }

        const data = doc.data();
        const content = document.getElementById('property-details-content');

        content.innerHTML = `
            <div class="grid grid-cols-2 gap-4">
                <div><strong>Type:</strong> ${data.type || 'N/A'}</div>
                <div><strong>Status:</strong> <span class="status-badge ${data.status === 'Available' ? 'status-available' : 'status-occupied'}">${data.status}</span></div>
                <div><strong>Unit #:</strong> ${data.unitNumber || 'N/A'}</div>
                <div><strong>Floor:</strong> ${data.floorNumber || 'N/A'}</div>
                <div><strong>Bedrooms:</strong> ${data.bedrooms || 0}</div>
                <div><strong>Bathrooms:</strong> ${data.bathrooms || 0}</div>
                <div><strong>Size:</strong> ${data.area || 'N/A'}</div>
                <div><strong>Rent:</strong> AED ${data.rentAmount ? data.rentAmount.toLocaleString() : 0}</div>
            </div>
            <div class="mt-4">
                <strong>Address:</strong><br>
                ${data.streetName || ''}, ${data.city || 'Dubai'}<br>
                <span class="text-xs text-slate-500">${data.locationCoordinates || ''}</span>
            </div>
        `;

        document.getElementById('detailsModalTitle').innerText = data.name || 'Property Details';
        document.getElementById('propertyDetailsModal').classList.remove('hidden');

    } catch (error) {
        console.error("Error fetching property details:", error);
    }
}

function closePropertyDetailsModal() {
    document.getElementById('propertyDetailsModal').classList.add('hidden');
}

// ---------------------------------------------------------
// DOCUMENT UPLOAD LOGIC
// ---------------------------------------------------------

const uploadModal = document.getElementById('uploadDocumentModal');
const uploadForm = document.getElementById('uploadDocumentForm');
const fileInput = document.getElementById('docFileInput');
let selectedFile = null;

function openUploadModal() {
    if (!currentUserId) {
        alert("Please select a user first.");
        return;
    }
    uploadModal.classList.remove('hidden');
    document.getElementById('selected-file-name').innerText = 'No file selected';
    document.getElementById('customTagGroup').classList.add('hidden');
    selectedFile = null;
}

function toggleCustomTagInput() {
    const category = document.getElementById('uploadDocCategory').value;
    const customGroup = document.getElementById('customTagGroup');
    if (category === 'Other') {
        customGroup.classList.remove('hidden');
    } else {
        customGroup.classList.add('hidden');
    }
}

function closeUploadModal() {
    uploadModal.classList.add('hidden');
    uploadForm.reset();
    document.getElementById('customTagGroup').classList.add('hidden');
    selectedFile = null;
}

function handleFileSelect(event) {
    selectedFile = event.target.files[0];
    if (selectedFile) {
        document.getElementById('selected-file-name').innerText = selectedFile.name;
        // Auto-fill name if empty
        const nameInput = document.getElementById('uploadDocName');
        if (!nameInput.value) {
            nameInput.value = selectedFile.name.split('.').slice(0, -1).join('.');
        }
    }
}

uploadForm.addEventListener('submit', async (e) => {
    e.preventDefault();
    if (!selectedFile) {
        alert("Please select a file first.");
        return;
    }

    const uploadBtn = document.getElementById('startUploadBtn');
    const originalText = uploadBtn.innerText;
    uploadBtn.innerText = 'Uploading...';
    uploadBtn.disabled = true;

    try {
        const docName = document.getElementById('uploadDocName').value;
        let category = document.getElementById('uploadDocCategory').value;

        if (category === 'Other') {
            const customTag = document.getElementById('uploadCustomTag').value.trim();
            if (!customTag) {
                alert("Please enter a custom tag name.");
                uploadBtn.innerText = originalText;
                uploadBtn.disabled = false;
                return;
            }
            category = customTag;
        }

        // 1. Upload to Firebase Storage
        const fileExtension = selectedFile.name.split('.').pop();
        const fileName = `${Date.now()}_${docName.replace(/\s+/g, '_')}.${fileExtension}`;
        const storageRef = storage.ref(`documents/${currentUserId}/${fileName}`);

        const uploadTask = await storageRef.put(selectedFile);
        const fileUrl = await uploadTask.ref.getDownloadURL();

        // 2. Save to Firestore
        const docData = {
            name: docName,
            category: category,
            fileUrl: fileUrl,
            fileName: fileName,
            uploadDate: firebase.firestore.FieldValue.serverTimestamp(),
            uploadedBy: auth.currentUser.uid
        };

        // Add role-specific ID
        const role = (currentUserData.role || '').toLowerCase();
        if (role === 'landlord') {
            docData.landlordId = currentUserId;
        } else if (role === 'vendor') {
            docData.vendorId = currentUserId;
        } else {
            docData.tenantId = currentUserId;
        }

        const docRef = await db.collection('documents').add(docData);

        // 3. Log Activity
        await logActivity(
            'Document Uploaded',
            `Admin uploaded "${docName}" for user ${currentUserData.fullName} (${currentUserData.role}).`,
            'Document',
            docRef.id
        );

        alert("Document uploaded successfully!");
        closeUploadModal();
        loadUserDocuments(currentUserId);

    } catch (error) {
        console.error("Error uploading document:", error);
        alert(`Upload failed: ${error.message}`);
    } finally {
        uploadBtn.innerText = originalText;
        uploadBtn.disabled = false;
    }
});
