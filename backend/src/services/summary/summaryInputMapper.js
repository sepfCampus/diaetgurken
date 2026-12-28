const dateFormatter = new Intl.DateTimeFormat("en-GB", {
    timeZone: "Europe/Vienna",
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
});

function hasContent(value) {
    if (value == null) return false;
    if (typeof value === "string") return value.trim().length > 0;
    if (Array.isArray(value)) return value.length > 0;
    if (typeof value === "object") return Object.keys(value).length > 0;
    return true;
}

function compact(value) {
    if (typeof value === "string") return value.trim();
    if (Array.isArray(value)) return value.map(compact).filter(hasContent);
    if (value && typeof value === "object") {
        return Object.fromEntries(
            Object.entries(value)
                .filter(([key]) => key !== "suggestions")
                .map(([key, item]) => [key, compact(item)])
                .filter(([, item]) => hasContent(item))
        );
    }
    return value;
}

function documentedElements(value) {
    if (!value || !Array.isArray(value.elements)) return hasContent(value) ? compact(value) : null;
    const elements = compact(value.elements);
    return elements.length ? { elements } : null;
}

function assessmentForSummary(assessment) {
    if (!assessment || !Array.isArray(assessment.elements)) return hasContent(assessment) ? compact(assessment) : null;

    const elements = assessment.elements
        .filter(item => item && item.noAnswerProvided !== true && typeof item.fieldName === "string")
        .map(item => ({ fieldName: item.fieldName, value: compact(item.value) }))
        // The form initializes unanswered yes/no fields to false. Their origin is ambiguous.
        .filter(item => hasContent(item.value) && item.value !== false);

    return elements.length ? { elements } : null;
}

function outcomeEntryForSummary(entry) {
    if (!entry || typeof entry !== "object") return null;

    const note = compact(entry.note);
    // A new follow-up conversation pre-fills progress with 50, without an assessment.
    const success = typeof entry.success === "number" && entry.success !== 50
        ? entry.success
        : null;
    const handlungsziele = Array.isArray(entry.handlungsziele)
        ? entry.handlungsziele.map(outcomeEntryForSummary).filter(Boolean)
        : [];
    const massnahmenziele = Array.isArray(entry.massnahmenziele)
        ? entry.massnahmenziele.map(outcomeEntryForSummary).filter(Boolean)
        : [];

    if (!hasContent(note) && success === null && !handlungsziele.length && !massnahmenziele.length) {
        return null;
    }

    const result = {};
    if (hasContent(entry.text)) result.text = entry.text.trim();
    if (success !== null) result.success = success;
    if (hasContent(note)) result.note = note;
    if (handlungsziele.length) result.handlungsziele = handlungsziele;
    if (massnahmenziele.length) result.massnahmenziele = massnahmenziele;
    return result;
}

function outcomeForSummary(outcome) {
    if (!outcome || !Array.isArray(outcome.elements)) return hasContent(outcome) ? compact(outcome) : null;
    const elements = outcome.elements.map(outcomeEntryForSummary).filter(Boolean);
    return elements.length ? { elements } : null;
}

function localDate(date) {
    const parts = Object.fromEntries(
        dateFormatter.formatToParts(date)
            .filter(part => ["year", "month", "day"].includes(part.type))
            .map(part => [part.type, part.value])
    );
    return `${parts.year}-${parts.month}-${parts.day}`;
}

function summaryInputForConversation(gespraech) {
    return {
        id: gespraech.id,
        datum: localDate(gespraech.datum),
        assessment: assessmentForSummary(gespraech.assessment),
        diagnosen: documentedElements(gespraech.diagnosen),
        ziele: documentedElements(gespraech.ziele),
        outcome: outcomeForSummary(gespraech.outcome),
        notizen: typeof gespraech.notizen === "string" && gespraech.notizen.trim()
            ? gespraech.notizen.trim()
            : null,
    };
}

module.exports = summaryInputForConversation;
