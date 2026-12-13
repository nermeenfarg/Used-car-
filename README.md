Used Cars Analysis
An end-to-end used-car market analysis in SQL Server and Power BI, ITC/DEPI graduation project, group ITC_ONL5_DAT1_G1, academic year 2026/2027.
SQL Server
Power BI
DAX
Star schema
T-SQL cleaning and star schema scripts
Desktop report, three pages
55 named measures in three display folders
One fact table, seven dimensions, eight tables, seven relationships

What the project does
We took one public file of used car listings from Kaggle: 188,533 rows and 13 columns, with the price, the engine and the colours written as free text. The work cleans that file in SQL Server, shapes it into a star schema, and reports it in Power BI, ending with 58 brands, 1,893 models, an average price of $43,878.02 and an average mileage of 65,705.30. The dashboard answers ten questions about price, mileage, condition, brand position and model year movement. There is no prediction or forecasting model in this project; it is a descriptive analysis of one snapshot.
Pipeline
Raw load. BULK INSERT of the comma separated file into dbo.raw, with every column NVARCHAR, FIRSTROW 2, a comma field terminator, ROWTERMINATOR 0x0a and code page 65001, so the load cannot fail on a type.
Staging table. clean_txt turns placeholders (an empty string, a dash, "not supported") into NULL and collapses repeated spaces; TRY_CAST into dbo.uc_stg keeps the raw text beside the typed value.
12-step cleaning script. Brands that had been cut at the first space are repaired (Land to Land Rover, Alfa to Alfa Romeo, Aston to Aston Martin); the five real fuels each take one label and the junk states become Unknown; colours are grouped from a keyword table of 14 colour groups; horsepower, engine size, cylinders, turbo, electric and transmission type are parsed out of the free text once per distinct value. The script writes dbo.used_cars_clean with 23 columns, the 13 from the file plus 10 derived.
Quality flags, no deletion. Every row is kept and a row that fails a check is flagged: invalid id, duplicate id, invalid model year (outside 1974 to 2024), invalid mileage (outside 0 to 405,000), invalid price (zero or less), plus a price outlier flag built from a log-price fence of three interquartile ranges inside each model that has at least 20 listings. One row of the 188,533 carries a flag.
Star schema script. The clean table leaves SQL Server as a semicolon separated file, lands in dbo.Raw_UsedCars, and is shaped through vw_Stg_Cars and vw_Stg_Keyed into Fact_UsedCars and seven dimension views. The script ends with a validation query and an orphan check.
The model
Eight tables: Fact_UsedCars at the grain of one listing per CarID, and Dim_Vehicle, Dim_Year, Dim_Condition, Dim_Powertrain, Dim_Color, Dim_PriceBand, Dim_MileageBand.
Seven relationships, one to many, single filter direction.
Readable text keys instead of anonymous integers, for example Ford | F-150 XL and Gasoline | Automatic | 8 | E0 | T1, so a wrong join is visible at a glance.
55 DAX measures on a _Measures table, split into three display folders: Market Overview 25, Vehicle Condition & Specifications 16, Brand & Price Intelligence 14.
Guards: COALESCE around every aggregate so a card shows 0 rather than blank, DIVIDE with a zero fallback so an empty selection cannot error, REMOVEFILTERS on the year dimension so the YoY measures stay between the same two model years, Total Brands counting only the brands that still have listings, a YoY Sample Note that fires under 500 listings, and outlier-free measures that sit beside the raw ones rather than replacing them.
Obsidian Gold theme, applied as one JSON file: #000000 page, #D4AF37 accent and borders, #FFD700 callouts, #A8893A labels, #8B3A3A for a bad value, twelve data colours inside the same gold family, Segoe UI with a 9 to 28 point type scale, and a style block for 25 visual types plus a wildcard block and a page block.
Dashboard
Page
What it answers
What sits on it
1. Market Overview
How large the market is and what a car costs
Total Cars, Average Price, Median Price, Most Listed Brand, Average Mileage; price and median price by model year, the fuel mix, the top ten brands, a brand table and a YoY insight strip
2. Vehicle Condition & Specifications
What condition, mileage and powertrain do to price
Accident Rate %, Clean Title %, Clean Title & No Accident %, Electric Share %, Turbo Share %; average price by condition, the mileage bands, the accident discount, horsepower and the cylinder profile
3. Brand & Price Intelligence
Where a brand sits against the market, and what the extreme prices do to the average
Brand Market Share %, Brand vs Market Price %, Price Outlier %, Price P90; brand rank by listings and by average price, brand against the market average, the price spread and the outlier-free comparison

The three pages share the same slicers (model year, brand, fuel group on page 1; model year, condition, fuel group on page 2; brand, model year, price band on page 3), so a reader who narrows the market once stays narrowed when they move on.
Key findings
188,533 listings, 58 brands, 1,893 models, model years 1974 to 2024, prices from $2,000 to $2,954,083 and mileages from 100 to 405,000.
Average price $43,878.02 and average mileage 65,705.30. The mean is pulled up by one listing that asks $2,954,083, which is a placeholder value in the source: it is flagged and kept, which is why the median and the outlier-free measures exist.
22.0% of the listings admit at least one accident (41,567), 76.7% report none (144,514) and 1.3% say nothing (2,452).
88.6% carry a clean title (167,114) and 11.4% have no title record (21,419). The clean title share is a share of all listings, so the rest are title unknown, not title bad.
Black (48,687, 25.8%) and white (43,815, 23.2%) cars are half the market.
Ford is the most listed brand at 23,088, then Mercedes-Benz 19,172, BMW 17,028, Chevrolet 16,335, Audi 10,887, Porsche 10,613 and Land Rover 9,514.
188,533 rows at the raw load, in staging and in the final table, and zero orphan rows across the seven relationships.
Repository contents
Item
What it is
README.md
this file
Cleaning script (SQL)
lands raw.csv, cleans it in the 12 steps above and writes dbo.used_cars_clean
Star schema script (SQL)
builds dbo.Raw_UsedCars, the staging and keyed views, Fact_UsedCars and the seven dimension views, then runs the validation query and the orphan check
measures.tmdl
the 55 DAX measures with their display folders and comments
Theme file (JSON)
Obsidian Gold, the report theme

The two SQL scripts, the measures file and the theme file are the code this project is about, and they belong in this repository next to this README.
Deliverables
Deliverable
Link
Project book, PDF
https://drive.google.com/file/d/1OXqeoaUzbkoZchtJFgsxCTtUoZHPnTQn/view
Presentation, Google Slides, built from the course template
https://docs.google.com/presentation/d/1wW-vfAYWBs-80pRQlRdR1PrzXRU90Hyd/edit
AI infographic, PNG 2560x1440 and a matching one-page PDF
https://drive.google.com/file/d/1ooS71z1UBQcdQtPgV3phvglkkjUzR0tp/view
Three minute video, recorded at 3:10
https://drive.google.com/file/d/1rJH9rNWuwKTo0p-l9rXCCAy5wWfkQkIJ/view
Code, two SQL scripts and the measures file
https://github.com/nermeenfarg/Used-car-

Team
Nermeen Elsayed Mohamed Farg
Nehal Atiya Abdo Mahmoud
Ahmed Sobhy Mohamed Eid
Supervisor: Eng. Ahmed Ayman
Limitations and what we could not verify yet
No card value in the book was read off the Power BI report. Every number comes from a SQL query, and the measures are written to be checked against those numbers but have not been reconciled one by one.
The row count inside Power BI after the import has not been recorded.
The brand count is an open check: the brand grouping in the cleaning session returned 77 rows while the validation query records 58 distinct brands, most likely case and spacing variants counted separately.
The star schema tests for the text price_outlier while the cleaning session we screenshotted writes Invalid Price, so the two need to be checked together.
One 2016 Tesla Model S P100D shows Unknown in the fuel type column although its engine text reads Electric Motor, so the electric share may be understated.
The Land Rover repair fixed the brand, but the model text still begins with Rover and needs a second pass.
The file has no listing date, so there is no time series here: where the book compares years it compares model years. Prices are in US dollars as recorded, with no currency conversion.
