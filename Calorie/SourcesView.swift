//
//  SourcesView.swift
//  Calorie
//
//  Citations for the health calculations the app makes.
//

import SwiftUI

struct HealthSource: Identifiable {
    let use: String
    let title: String
    let url: URL
    var id: String { title }
}

enum HealthSources {
    static let all: [HealthSource] = [
        HealthSource(
            use: "Resting metabolism (Mifflin-St Jeor equation)",
            title: "Mifflin MD, St Jeor ST, et al. A new predictive equation for resting energy expenditure in healthy individuals. Am J Clin Nutr. 1990;51(2):241–247.",
            url: URL(string: "https://pubmed.ncbi.nlm.nih.gov/2305711/")!),
        HealthSource(
            use: "Accuracy of the Mifflin-St Jeor equation",
            title: "Frankenfield D, Roth-Yousey L, Compher C. Comparison of predictive equations for resting metabolic rate in healthy nonobese and obese adults: a systematic review. J Am Diet Assoc. 2005;105(5):775–789.",
            url: URL(string: "https://pubmed.ncbi.nlm.nih.gov/15883556/")!),
        HealthSource(
            use: "Weekly pace, daily calorie change and minimum daily calories",
            title: "National Heart, Lung, and Blood Institute (NIH). Aim for a Healthy Weight: Calories.",
            url: URL(string: "https://www.nhlbi.nih.gov/health/educational/lose_wt/eat/calories.htm")!),
        HealthSource(
            use: "A more detailed weight plan",
            title: "National Institute of Diabetes and Digestive and Kidney Diseases (NIH). Body Weight Planner.",
            url: URL(string: "https://www.niddk.nih.gov/bwp")!),
        HealthSource(
            use: "Protein goal (1.6 g per kg of body weight)",
            title: "Morton RW, et al. A systematic review, meta-analysis and meta-regression of the effect of protein supplementation on resistance training-induced gains in muscle mass and strength in healthy adults. Br J Sports Med. 2018;52(6):376–384.",
            url: URL(string: "https://pubmed.ncbi.nlm.nih.gov/28698222/")!),
        HealthSource(
            use: "Carb and fat split",
            title: "Institute of Medicine. Dietary Reference Intakes for Energy, Carbohydrate, Fiber, Fat, Fatty Acids, Cholesterol, Protein, and Amino Acids. National Academies Press, 2005.",
            url: URL(string: "https://nap.nationalacademies.org/catalog/10490")!),
        HealthSource(
            use: "Fiber goal (14 g per 1,000 calories) and sodium limit (2,300 mg)",
            title: "U.S. Food and Drug Administration. Daily Value on the Nutrition and Supplement Facts Labels.",
            url: URL(string: "https://www.fda.gov/food/nutrition-facts-label/daily-value-nutrition-and-supplement-facts-labels")!),
        HealthSource(
            use: "Total sugar limit (90 g)",
            title: "Regulation (EU) No 1169/2011, Annex XIII: Reference intakes for adults.",
            url: URL(string: "https://www.legislation.gov.uk/eur/2011/1169/annex/XIII")!),
        HealthSource(
            use: "General healthy eating guidance",
            title: "U.S. Department of Agriculture and U.S. Department of Health and Human Services. Dietary Guidelines for Americans.",
            url: URL(string: "https://www.dietaryguidelines.gov/")!),
    ]
}

/// Lists the sources behind FreeTrak's calorie and macro calculations, with links.
struct SourcesView: View {
    var showsDoneButton = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        CleanForm(subtitle: "FreeTrak", title: "Sources", onClose: showsDoneButton ? { dismiss() } : nil) {
            Section {
                ForEach(HealthSources.all) { source in
                    Link(destination: source.url) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(source.use)
                                .font(.system(.body, weight: .semibold))
                                .multilineTextAlignment(.leading)
                            Text(source.title)
                                .font(Clean.finePrint)
                                .multilineTextAlignment(.leading)
                                .foregroundStyle(Clean.dim)
                            Label("Open source", systemImage: "arrow.up.right.square")
                                .font(.system(.subheadline, weight: .medium))
                        }
                        .padding(.vertical, 2)
                    }
                    .accessibilityHint("Opens the source in Safari")
                }
            } footer: {
                Text("Calories per day are estimated with the Mifflin-St Jeor equation, multiplied by a standard activity factor (1.2 to 1.9). Changing your weight by about 1 kg takes roughly 7,700 kcal, so the daily adjustment is your weekly pace × 1,100 kcal. Goals are never set below 1,200 kcal (women) or 1,500 kcal (men). Protein is 1.6 g per kg of body weight, and the remaining calories are split 55% carbs and 45% fat. For comparison, the Institute of Medicine recommends 45–65% of calories from carbs and 20–35% from fat. The fiber goal is 14 g per 1,000 kcal, which matches the FDA’s 28 g at 2,000 kcal. The sodium limit is the FDA’s 2,300 mg. The sugar limit is 90 g of total sugar, which includes the natural sugar in fruit and milk. These are estimates for healthy adults, not medical advice.")
            }

            Section {} footer: {
                Text(Disclaimer.text)
            }
        }
    }
}
