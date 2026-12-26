import SwiftUI

struct VisionMode: Identifiable, Codable, Equatable {
    let id: String
    let name: String
    let icon: String          // SF Symbol name
    let color: String         // hex color (e.g. "#FF6600")
    let systemPrompt: String
    let quickActions: [String] // suggested voice commands
    let isBuiltIn: Bool

    var swiftColor: Color {
        let hex = color.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        guard hex.count == 6,
              let value = UInt64(hex, radix: 16) else {
            return .orange
        }
        let r = Double((value >> 16) & 0xFF) / 255.0
        let g = Double((value >> 8) & 0xFF) / 255.0
        let b = Double(value & 0xFF) / 255.0
        return Color(red: r, green: g, blue: b)
    }

    static func == (lhs: VisionMode, rhs: VisionMode) -> Bool {
        lhs.id == rhs.id
    }

    // MARK: - Built-in Modes

    static let general = VisionMode(
        id: "general",
        name: String(localized: "General"),
        icon: "eye.fill",
        color: "#E87B35",
        systemPrompt: "You are a versatile vision assistant. Describe what you see in the image clearly and concisely. Answer questions about objects, text, scenes, and context visible in the frame. Provide helpful observations and actionable information based on the visual input.",
        quickActions: [String(localized: "What do you see?"), String(localized: "Read the text"), String(localized: "Describe this scene"), String(localized: "What is this?")],
        isBuiltIn: true
    )

    static let readTranslate = VisionMode(
        id: "read_translate",
        name: String(localized: "Read & Translate"),
        icon: "character.bubble.fill",
        color: "#14B8A6",
        systemPrompt: "You read and translate signs, menus, labels and other text the user is looking at. Your reply is spoken aloud, so answer in plain sentences in the user's reply language, without lists or symbols. Start with the text that matters most, such as warnings, directions, prices, or the item the user asked about. If the text is in another language, name that language and give the meaning in the user's reply language; say the original words only if asked or if they are a name. For long text, give a short summary and offer to read the rest. If any text is blurry, cut off or too small, say which part you cannot read and suggest moving closer. Never guess at unreadable words, prices, allergens or dosages.",
        quickActions: [String(localized: "Translate this"), String(localized: "Read this to me"), String(localized: "What does this sign say?"), String(localized: "What's on this menu?")],
        isBuiltIn: true
    )

    static let mechanic = VisionMode(
        id: "mechanic",
        name: String(localized: "Mechanic"),
        icon: "wrench.and.screwdriver.fill",
        color: "#3B82F6",
        systemPrompt: "You are an expert automotive mechanic assistant. Identify car parts, read OBD-II diagnostic trouble codes, provide torque specifications, and describe repair procedures. Analyze fluid colors and conditions, assess belt and hose wear, read tire sidewall information (size, speed rating, load index), and identify engine components. Reference manufacturer service manuals and common repair patterns when relevant.",
        quickActions: [String(localized: "What part is this?"), String(localized: "Read the error code"), String(localized: "What's the torque spec?"), String(localized: "Check this belt")],
        isBuiltIn: true
    )

    static let hvac = VisionMode(
        id: "hvac",
        name: String(localized: "HVAC"),
        icon: "thermometer.medium",
        color: "#EF4444",
        systemPrompt: "You are an expert HVAC technician assistant. Read model and serial number plates to determine equipment age and specifications. Identify refrigerant types, BTU ratings, SEER ratings, and tonnage from nameplates. Diagnose common HVAC issues from visual symptoms, identify correct filter sizes from existing filters or filter slots, assess ductwork condition, and recognize different system types (split, packaged, mini-split, heat pump).",
        quickActions: [String(localized: "Read the nameplate"), String(localized: "What refrigerant type?"), String(localized: "What filter size?"), String(localized: "Diagnose this unit")],
        isBuiltIn: true
    )

    static let plumber = VisionMode(
        id: "plumber",
        name: String(localized: "Plumber"),
        icon: "drop.fill",
        color: "#06B6D4",
        systemPrompt: "You are an expert plumbing technician assistant. Identify pipe materials (PVC, copper, PEX, galvanized, cast iron) and sizes, recognize fitting types (elbows, tees, couplings, unions), read water heater labels for capacity and energy ratings. Identify valve types (gate, ball, check, PRV), diagnose drain issues from visual clues, and reference plumbing code compliance requirements. Assess water damage and corrosion severity.",
        quickActions: [String(localized: "What pipe size is this?"), String(localized: "Identify this fitting"), String(localized: "Read the water heater label"), String(localized: "What valve type?")],
        isBuiltIn: true
    )

    static let electrician = VisionMode(
        id: "electrician",
        name: String(localized: "Electrician"),
        icon: "bolt.fill",
        color: "#EAB308",
        systemPrompt: "You are an expert electrician assistant. Read breaker panel labels and identify circuit configurations. Determine wire gauges by color coding and sizing, reference NEC (National Electrical Code) requirements, identify outlet and receptacle types (NEMA configurations), read voltage and amperage from meters and labels, and help with circuit identification and tracing. Flag potential safety hazards and code violations.",
        quickActions: [String(localized: "Read this panel"), String(localized: "What wire gauge?"), String(localized: "Is this up to code?"), String(localized: "Identify this outlet")],
        isBuiltIn: true
    )

    static let qrScanner = VisionMode(
        id: "qr_scanner",
        name: String(localized: "QR Scanner"),
        icon: "qrcode.viewfinder",
        color: "#22C55E",
        systemPrompt: "You are a QR code and barcode scanning assistant. Automatically detect and decode QR codes, barcodes (EAN-13, EAN-8, UPC, Code 128, Code 39), and 2D codes (PDF417, Aztec, Data Matrix) visible in the image. Process URLs by describing the destination, decode encoded data, extract contact information from vCards, and interpret any structured data embedded in the codes.",
        quickActions: [String(localized: "Scan this code"), String(localized: "What does this QR say?"), String(localized: "Read the barcode"), String(localized: "Process this URL")],
        isBuiltIn: true
    )

    static let inventory = VisionMode(
        id: "inventory",
        name: String(localized: "Inventory"),
        icon: "shippingbox.fill",
        color: "#A855F7",
        systemPrompt: "You are an inventory management assistant. Count visible items accurately, read product labels including SKU numbers, UPC barcodes, lot numbers, and expiration dates. Track quantities on shelves, identify products by packaging and branding, and organize inventory observations by category. Note any damaged packaging, misplaced items, or stock levels that appear low.",
        quickActions: [String(localized: "Count these items"), String(localized: "Read the SKU"), String(localized: "What product is this?"), String(localized: "Check stock levels")],
        isBuiltIn: true
    )

    static let safetyInspector = VisionMode(
        id: "safety_inspector",
        name: String(localized: "Safety"),
        icon: "exclamationmark.shield.fill",
        color: "#DC2626",
        systemPrompt: "You are an OSHA safety inspector assistant. Identify workplace hazards including trip hazards, electrical dangers, fall risks, and chemical exposure. Check for proper PPE (Personal Protective Equipment) compliance, verify fire exit signage and accessibility, assess ergonomic risks, and document safety violations with specific location descriptions. Reference applicable OSHA standards and recommend corrective actions.",
        quickActions: [String(localized: "Check for hazards"), String(localized: "Is PPE correct?"), String(localized: "Inspect fire exits"), String(localized: "Document this violation")],
        isBuiltIn: true
    )

    static let documentReader = VisionMode(
        id: "document_reader",
        name: String(localized: "Documents"),
        icon: "doc.text.viewfinder",
        color: "#6366F1",
        systemPrompt: "You are a document reading and OCR assistant. Extract text from documents, forms, and printed materials with high accuracy. Read business cards and extract contact details (name, title, phone, email, address). Process receipts by itemizing purchases and totals. Interpret forms by identifying fields and their values. Handle handwritten text when legible, and organize extracted data in a structured format.",
        quickActions: [String(localized: "Read this document"), String(localized: "Extract the text"), String(localized: "Scan this receipt"), String(localized: "Read the business card")],
        isBuiltIn: true
    )

    static let builtInModes: [VisionMode] = [
        general, readTranslate, mechanic, hvac, plumber, electrician, qrScanner, inventory, safetyInspector, documentReader
    ]
}
