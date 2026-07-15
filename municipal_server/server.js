const express = require('express');
const multer = require('multer');
const cors = require('cors');
const path = require('path');
const fs = require('fs');

const app = express();
app.use(cors());
app.use(express.json());

// Directories
const uploadDir = path.join(__dirname, 'public/uploads');
const dataFile = path.join(__dirname, 'complaints.json');

if (!fs.existsSync(uploadDir)) {
    fs.mkdirSync(uploadDir, { recursive: true });
}

// Serve static files for Citizen Web App (root) and Admin Dashboard (/admin)
app.use(express.static(path.join(__dirname, 'public')));
app.use('/admin', express.static(path.join(__dirname, 'admin')));

// In-Memory fallback if file doesn't exist, otherwise read from file
let complaints = [];
if (fs.existsSync(dataFile)) {
    try {
        const data = fs.readFileSync(dataFile, 'utf8');
        complaints = JSON.parse(data);
    } catch (e) {
        console.error("Error reading complaints.json:", e);
    }
} else {
    // Seed with mock data
    complaints = [
        {
            id: 1,
            category: "कचरा फैलाना",
            latitude: 28.7041,
            longitude: 77.1025,
            photoUrl: "https://images.unsplash.com/photo-1532996122724-e3c354a0b15b?ixlib=rb-1.2.1&auto=format&fit=crop&w=500&q=60",
            timestamp: new Date(Date.now() - 86400000).toISOString(),
            status: "Pending",
            challanAmount: 1000
        },
        {
            id: 2,
            category: "सार्वजनिक स्थान पर थूकना/पीक",
            latitude: 28.5355,
            longitude: 77.3910,
            photoUrl: "https://images.unsplash.com/photo-1628193889100-3605e5579f18?ixlib=rb-1.2.1&auto=format&fit=crop&w=500&q=60",
            timestamp: new Date(Date.now() - 3600000).toISOString(),
            status: "Approved",
            challanAmount: 500
        }
    ];
    saveComplaints();
}

function saveComplaints() {
    fs.writeFileSync(dataFile, JSON.stringify(complaints, null, 2));
}

// Image storage configuration
const storage = multer.diskStorage({
    destination: (req, file, cb) => { cb(null, uploadDir); },
    filename: (req, file, cb) => { cb(null, Date.now() + '-' + file.originalname); }
});
const upload = multer({ storage: storage });

// 1. API to submit complaint from Mobile App / Web App
app.post('/api/complaints', upload.single('photo'), (req, res) => {
    try {
        const { category, latitude, longitude, timestamp } = req.body;
        if (!req.file) {
            return res.status(400).json({ success: false, message: 'फोटो अपलोड नहीं हुई!' });
        }

        // Fix path to use relative url for uploads so it works regardless of localhost port
        const newComplaint = {
            id: complaints.length > 0 ? Math.max(...complaints.map(c => c.id)) + 1 : 1,
            category: category || 'कचरा फैलाना',
            latitude: parseFloat(latitude) || 0.0,
            longitude: parseFloat(longitude) || 0.0,
            photoUrl: `/uploads/${req.file.filename}`,
            timestamp: timestamp || new Date().toISOString(),
            status: 'Pending', // Pending, Approved, Rejected
            challanAmount: category === 'सार्वजनिक स्थान पर थूकना/पीक' ? 500 : 1000
        };

        complaints.push(newComplaint);
        saveComplaints();
        console.log("New Complaint Logged:", newComplaint);
        res.status(201).json({ success: true, message: 'शिकायत सफलतापूर्वक दर्ज हुई।' });
    } catch (error) {
        console.error("Error creating complaint:", error);
        res.status(500).json({ success: false, message: error.message });
    }
});

// 2. API to get all complaints for Admin Dashboard
app.get('/api/admin/complaints', (req, res) => {
    res.json({ success: true, data: complaints });
});

// 3. API to update status of a complaint by Admin
app.patch('/api/admin/complaints/:id', (req, res) => {
    const { id } = req.params;
    const { status } = req.body;
    const complaint = complaints.find(c => c.id === parseInt(id));
    
    if (complaint) {
        complaint.status = status;
        saveComplaints();
        console.log(`Complaint ID ${id} status updated to ${status}`);
        return res.json({ success: true, message: `Status updated to ${status}` });
    }
    res.status(404).json({ success: false, message: 'शिकायत नहीं मिली।' });
});

app.listen(5000, () => console.log('Server running on port 5000...'));
