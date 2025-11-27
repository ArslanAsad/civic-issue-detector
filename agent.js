// Civic Issue Detector Agent

// Team: Arslan Asad (PM), Aakash Ijaz (QA), Muhammad Khan (ML)
// Course: Fundamentals of SPM

require('dotenv').config();

const express = require('express');
const { pipeline } = require('@xenova/transformers');

const app = express();
const PORT = 5001; // Specific port for this worker

// Middleware to parse JSON bodies
app.use(express.json());

// Serve frontend from /public
app.use(express.static('public'));

// --- AGENT CONFIGURATION ---
const AGENT_NAME = "CivicIssueDetector";

// Using BART-Large-MNLI for Zero-Shot Classification (No training required)
// Model will be downloaded automatically on first use (~1.5GB)
const MODEL_NAME = "Xenova/bart-large-mnli";

// Candidate labels for classification
const LABELS = [
    "Roadblock",
    "Waste Management",
    "Water Shortage",
    "Electricity Failure",
    "Traffic Jam",
    "General Inquiry"
];

// Initialize classifier (will be loaded on first request)
let classifier = null;
let modelLoading = false;
let modelLoadPromise = null;

// Function to load the model
async function loadModel() {
    if (classifier) {
        return classifier;
    }
    
    if (modelLoading && modelLoadPromise) {
        return modelLoadPromise;
    }
    
    modelLoading = true;
    modelLoadPromise = (async () => {
        try {
            console.log(`[${AGENT_NAME}] Loading AI model (this may take a minute on first run)...`);
            classifier = await pipeline(
                "zero-shot-classification",
                MODEL_NAME,
                { quantized: false } // Use full precision model for better accuracy
            );
            console.log(`[${AGENT_NAME}] Model loaded successfully!`);
            modelLoading = false;
            return classifier;
        } catch (error) {
            modelLoading = false;
            modelLoadPromise = null;
            throw error;
        }
    })();
    
    return modelLoadPromise;
}

// --- 1. HEALTH CHECK ---
app.get('/health', (req, res) => {
    console.log(`[${AGENT_NAME}] Health check received.`);
    res.json({ status: "I’m up and ready", agent: AGENT_NAME });
});

// --- 2. MAIN INTENT HANDLER ---
app.post('/api/civic-agent', async (req, res) => {
    const { agent_name, intent, input } = req.body;

    console.log(`[${AGENT_NAME}] Received input: "${input}"`);

    // Handshake Validation
    if (agent_name !== AGENT_NAME) {
        console.warn(`[${AGENT_NAME}] Handshake failed. Expected ${AGENT_NAME}, got ${agent_name}`);
        return res.status(400).json({ status: "error", message: "Wrong agent target" });
    }

    try {
        // Load model if not already loaded
        const model = await loadModel();
        
        // Logic: Classify using local model
        console.log(`[${AGENT_NAME}] Classifying input with local AI model...`);

        const result = await model(input, LABELS);

        // Parse AI Response
        const topCategory = result.labels && result.labels.length > 0 ? result.labels[0] : "Unknown";
        const topScore = result.scores && result.scores.length > 0 ? result.scores[0] : 0;
        const confidencePct = (topScore * 100).toFixed(2) + "%";

        // Logic: Determine Urgency based on category
        let urgencyLevel = "Low";
        if (["Roadblock", "Electricity Failure"].includes(topCategory)) urgencyLevel = "High";
        if (["Water Shortage", "Traffic Jam"].includes(topCategory)) urgencyLevel = "Medium";

        // Construct Standardized Response
        const responsePayload = {
            status: "success",
            agent_name: AGENT_NAME,
            output: {
                original_text: input,
                category: topCategory,
                confidence: confidencePct,
                urgency: urgencyLevel,
                action: "Logged to dashboard database",
                timestamp: new Date().toISOString()
            }
        };

        console.log(`[${AGENT_NAME}] Success. Classified as: ${topCategory}`);

        // Simulating "Long Term Memory" persistence
        // In a real app: await database.save(responsePayload);

        res.json(responsePayload);
    } catch (error) {
        console.error(`[${AGENT_NAME}] AI Model Error:`, error.message);
        console.error(`[${AGENT_NAME}] Error details:`, error);

        res.status(500).json({
            status: "error",
            message: "AI classification failed",
            details: error.message
        });
    }
});

// Start the Server
app.listen(PORT, async () => {
    console.log(`\n--- ${AGENT_NAME} ONLINE ---`);
    console.log(`Listening on http://localhost:${PORT}`);
    console.log(`Web UI: http://localhost:${PORT}/`);
    console.log(`Health Check: http://localhost:${PORT}/health`);
    console.log(`Endpoint: http://localhost:${PORT}/api/civic-agent`);
    console.log(`\nNote: Model will be downloaded automatically on first request (~1.5GB)`);
    console.log(`Model cache location: ~/.cache/huggingface/hub/\n`);
    
    // Pre-load model in background (optional - comment out if you want lazy loading)
    // loadModel().catch(err => console.log(`[${AGENT_NAME}] Model will load on first request`));
});

