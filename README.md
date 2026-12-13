# 🚗 Intelligent Used Car Valuation | Power BI + SQL

### How Mileage, Year & Brand Affect Used Car Price

![Cover](cover.jpg)

> **Live Demo:** [Click here to view Dashboard](https://nermeenfarg.github.io/Used-car-/)
> **Tools:** Power BI | SQL | DAX | Star Skima | Data Modeling

---

## 📊 Key Insights - At a Glance

| KPI | Value |
| --- | --- |
| **Total Cars** | 188.53K |
| **Total Brands** | 58 |
| **Total Models** | 1.91K |
| **Average Price** | $44K |
| **Median Price** | $30.83K |
| **Average Mileage** | 65.71K |
| **Most Listed Brand** | Ford - 23.09K |
| **Clean Title** | 88.64% |
| **Accident Rate** | 22.05% |
| **Accident Discount** | 48.32% |
| **Premium Share** | 5.56% |

---

## 📈 1. Market Overview

![Market Overview](market%20overview.jpg)

**What we found:**
- Ford is the king of the market with 23.09K listings.
- Gasoline dominates with **87.7%** of fuel mix.
- Median price drops as mileage increases.
- Most listed colors: Black, White, Gray, Silver.

---

## 🔧 2. Vehicle Condition & Specs

![Vehicle Condition](condition.jpg)

**What we found:**
- **88.64%** Clean Title, **22.05%** Accident Reported.
- Cars with accident history lose almost **48%** of their price.
- Average Horsepower: **343 HP**
- Average Mileage: **65.71K**
- Newer cars (2020+) have much lower mileage and higher clean title %.

---

## 💰 3. Brand & Price Intelligence

![Brand & Price](price.jpg)

**What we found:**
- **Median Price by Era:** 2020+ = $51K, 2015-2019 = $31K, 2010-2014 = $16K.
- Top-End Price: **$78.5K**
- Outliers only **0.6%** - very clean data after SQL cleaning.
- Luxury brands (Porsche, Mercedes, BMW) hold value much better than mass brands.

---

## ⭐ 4. Star Skima - Data Model

![Star Skima](Star%20Skima.jpg)

**Fact Table:** `Fact_UsedCars` - Price, Mileage, Horsepower, EngineSize
**7 Dimensions:** Dim_Vehicle, Dim_Condition, Dim_Powertrain, Dim_Year, Dim_Color, Dim_PriceBand, Dim_MileageBand

> Relationship: One-to-Many, Single Direction

---

## 🛠️ Tools & Skills
- Power BI - Dashboard Design, DAX, Bookmarks
- SQL - Cleaning, Star Skima, Views
- Data Modeling - Fact & Dimensions
- Storytelling - From Data to Decision

---

## 👩‍💻 Author
**Nermeen Farg**
Data Analyst | Power BI | SQL

🔗 [LinkedIn](https://www.linkedin.com/in/nermeen-farg) | 📂 [All Projects](https://github.com/nermeenfarg)
