const summaryInputForConversation = require("../src/services/summary/summaryInputMapper");

test("übergibt bei einem neuen Gespräch nur das tatsächlich eingetragene Ziel", () => {
    const conversation = {
        id: 1,
        datum: new Date("2026-12-03T00:00:00.000Z"),
        assessment: {
            elements: [
                { fieldName: "bmi", value: null },
                { fieldName: "chewing", value: false, noAnswerProvided: true },
            ],
        },
        diagnosen: {
            elements: [],
            suggestions: {
                problem: [{ suggestedValue: "Übergewicht", conditions: [{ fieldName: "bmi", compareValue: 25 }] }],
            },
        },
        ziele: {
            elements: [{ text: "Mehr Essen", handlungsziele: [], massnahmenziele: [] }],
            suggestions: {
                handlungsziele: [{ suggestedValue: "Täglich mindestens 3 Mahlzeiten einnehmen" }],
                massnahmenziele: [{ suggestedValue: "Trinkprotokoll anlegen" }],
            },
        },
        outcome: { elements: [] },
        notizen: "   ",
    };

    expect(summaryInputForConversation(conversation)).toEqual({
        id: 1,
        datum: "2026-12-03",
        assessment: null,
        diagnosen: null,
        ziele: { elements: [{ text: "Mehr Essen" }] },
        outcome: null,
        notizen: null,
    });
});
