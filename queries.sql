/* =====================================================================
   USED CARS – SQL SERVER (T-SQL) STAR SCHEMA
   Same logic and column names as the Power Query scripts.
   Source file: ';' delimited, no header, UTF-8 with BOM, "NULL" as text.
   Compatible with SQL Server 2014 (no CREATE OR ALTER, no UTF-8 code page; the 3 BOM bytes
   are read as 1252 characters and removed in vw_Stg_Cars).
   ===================================================================== */

-- 1) RAW LANDING TABLE – everything as text so the load can never fail on a type
IF OBJECT_ID('dbo.Raw_UsedCars') IS NOT NULL DROP TABLE dbo.Raw_UsedCars;
CREATE TABLE dbo.Raw_UsedCars (
    CarID NVARCHAR(40), Brand NVARCHAR(100), Model NVARCHAR(200), ModelYear NVARCHAR(10),
    Mileage NVARCHAR(20), FuelType NVARCHAR(50), EngineDescription NVARCHAR(300),
    Horsepower NVARCHAR(20), EngineSize NVARCHAR(20), CylindersNum NVARCHAR(10),
    IsElectric NVARCHAR(5), IsTurbo NVARCHAR(5), TransmissionRaw NVARCHAR(100),
    TransmissionType NVARCHAR(50), Gears NVARCHAR(10), ExteriorColorRaw NVARCHAR(100),
    ExteriorColor NVARCHAR(50), InteriorColorRaw NVARCHAR(100), InteriorColor NVARCHAR(50),
    AccidentRaw NVARCHAR(20), CleanTitleRaw NVARCHAR(20), Price NVARCHAR(20), QualityFlag NVARCHAR(100)
);

BULK INSERT dbo.Raw_UsedCars
FROM 'C:\Data\Used_cars_clean.csv'
WITH (FIELDTERMINATOR = ';', ROWTERMINATOR = '0x0d0a', CODEPAGE = '1252', FIRSTROW = 1, TABLOCK);
GO

-- 2) STAGING VIEW – typed, NULL-fixed, with all keys
IF OBJECT_ID('dbo.vw_Stg_Cars', 'V') IS NOT NULL DROP VIEW dbo.vw_Stg_Cars;
GO
CREATE VIEW dbo.vw_Stg_Cars AS
SELECT
    TRY_CAST(REPLACE(REPLACE(CarID, NCHAR(65279), ''), N'ï»¿', '') AS INT)  AS CarID,
    LTRIM(RTRIM(Brand))                                                      AS Brand,
    LTRIM(RTRIM(Model))                                                      AS Model,
    TRY_CAST(ModelYear AS INT)                                               AS ModelYear,
    TRY_CAST(Mileage   AS INT)                                               AS Mileage,
    FuelType,
    TRY_CAST(NULLIF(Horsepower,  'NULL') AS DECIMAL(9,2))                    AS Horsepower,
    TRY_CAST(NULLIF(EngineSize,  'NULL') AS DECIMAL(5,2))                    AS EngineSize,
    TRY_CAST(NULLIF(CylindersNum,'NULL') AS INT)                             AS CylindersNum,
    TRY_CAST(IsElectric AS INT)                                              AS IsElectric,
    TRY_CAST(IsTurbo    AS INT)                                              AS IsTurbo,
    TransmissionType,
    COALESCE(NULLIF(ExteriorColor,'NULL'), 'Unknown')                        AS ExteriorColor,
    COALESCE(NULLIF(InteriorColor,'NULL'), 'Unknown')                        AS InteriorColor,
    CASE AccidentRaw   WHEN 'No' THEN 'No Accident' WHEN 'Yes' THEN 'Accident Reported' ELSE 'Unknown' END AS AccidentHistory,
    CASE CleanTitleRaw WHEN 'Yes' THEN 'Clean Title' ELSE 'Title Unknown' END AS TitleStatus,
    TRY_CAST(Price AS INT)                                                   AS Price,
    NULLIF(QualityFlag,'NULL')                                               AS QualityFlag
FROM dbo.Raw_UsedCars;
GO

-- 3) KEYED VIEW (derived labels + surrogate keys)
IF OBJECT_ID('dbo.vw_Stg_Keyed', 'V') IS NOT NULL DROP VIEW dbo.vw_Stg_Keyed;
GO
CREATE VIEW dbo.vw_Stg_Keyed AS
SELECT s.*,
    COALESCE(CAST(s.CylindersNum AS VARCHAR(5)), 'N/A')                      AS Cylinders,
    CASE WHEN s.FuelType = 'Electric' THEN 'Electric'
         WHEN s.FuelType IN ('Hybrid','Plug-In Hybrid') THEN 'Hybrid'
         WHEN s.FuelType = 'Diesel' THEN 'Diesel'
         WHEN s.FuelType IN ('Gasoline','E85 Flex Fuel') THEN 'Gasoline / Flex'
         ELSE 'Unknown' END                                                  AS FuelGroup,
    s.Brand + ' | ' + s.Model                                                AS VehicleKey,
    s.AccidentHistory + ' | ' + s.TitleStatus                                AS ConditionKey,
    s.FuelType + ' | ' + s.TransmissionType + ' | ' + COALESCE(CAST(s.CylindersNum AS VARCHAR(5)),'N/A')
        + ' | E' + CAST(s.IsElectric AS VARCHAR(1)) + ' | T' + CAST(s.IsTurbo AS VARCHAR(1)) AS PowertrainKey,
    s.ExteriorColor + ' | ' + s.InteriorColor                                AS ColorKey,
    CASE WHEN s.Price < 10000 THEN 1 WHEN s.Price < 25000 THEN 2 WHEN s.Price < 50000 THEN 3
         WHEN s.Price < 100000 THEN 4 ELSE 5 END                             AS PriceBandKey,
    CASE WHEN s.Mileage < 25000 THEN 1 WHEN s.Mileage < 50000 THEN 2 WHEN s.Mileage < 100000 THEN 3
         WHEN s.Mileage < 150000 THEN 4 ELSE 5 END                           AS MileageBandKey,
    CASE WHEN COALESCE(s.QualityFlag,'') LIKE '%price_outlier%' OR s.Price = 2954083 THEN 1 ELSE 0 END AS IsPriceOutlier
FROM dbo.vw_Stg_Cars s;
GO

-- 4) FACT
IF OBJECT_ID('dbo.Fact_UsedCars', 'V') IS NOT NULL DROP VIEW dbo.Fact_UsedCars;
GO
CREATE VIEW dbo.Fact_UsedCars AS
SELECT CarID, VehicleKey, ModelYear, ConditionKey, PowertrainKey, ColorKey,
       PriceBandKey, MileageBandKey, Price, Mileage, Horsepower, EngineSize, IsPriceOutlier
FROM dbo.vw_Stg_Keyed;
GO

-- 5) DIMENSIONS
IF OBJECT_ID('dbo.Dim_Vehicle', 'V') IS NOT NULL DROP VIEW dbo.Dim_Vehicle;
GO
CREATE VIEW dbo.Dim_Vehicle AS
SELECT DISTINCT VehicleKey, Brand, Model FROM dbo.vw_Stg_Keyed;
GO

IF OBJECT_ID('dbo.Dim_Year', 'V') IS NOT NULL DROP VIEW dbo.Dim_Year;
GO
CREATE VIEW dbo.Dim_Year AS
SELECT DISTINCT ModelYear,
    CASE WHEN ModelYear < 2000 THEN 'Pre-2000' WHEN ModelYear < 2010 THEN '2000-2009'
         WHEN ModelYear < 2015 THEN '2010-2014' WHEN ModelYear < 2020 THEN '2015-2019' ELSE '2020+' END AS Era,
    CASE WHEN ModelYear < 2000 THEN 1 WHEN ModelYear < 2010 THEN 2
         WHEN ModelYear < 2015 THEN 3 WHEN ModelYear < 2020 THEN 4 ELSE 5 END AS EraSort
FROM dbo.vw_Stg_Keyed;
GO

IF OBJECT_ID('dbo.Dim_Condition', 'V') IS NOT NULL DROP VIEW dbo.Dim_Condition;
GO
CREATE VIEW dbo.Dim_Condition AS
SELECT DISTINCT ConditionKey, AccidentHistory, TitleStatus,
    (CASE AccidentHistory WHEN 'No Accident' THEN 1 WHEN 'Accident Reported' THEN 2 ELSE 3 END) * 10
  + (CASE TitleStatus WHEN 'Clean Title' THEN 1 ELSE 2 END) AS SortOrder
FROM dbo.vw_Stg_Keyed;
GO

IF OBJECT_ID('dbo.Dim_Powertrain', 'V') IS NOT NULL DROP VIEW dbo.Dim_Powertrain;
GO
CREATE VIEW dbo.Dim_Powertrain AS
SELECT DISTINCT PowertrainKey, FuelType, FuelGroup, TransmissionType, Cylinders, IsElectric, IsTurbo
FROM dbo.vw_Stg_Keyed;
GO

IF OBJECT_ID('dbo.Dim_Color', 'V') IS NOT NULL DROP VIEW dbo.Dim_Color;
GO
CREATE VIEW dbo.Dim_Color AS
SELECT DISTINCT ColorKey, ExteriorColor, InteriorColor FROM dbo.vw_Stg_Keyed;
GO

IF OBJECT_ID('dbo.Dim_PriceBand', 'V') IS NOT NULL DROP VIEW dbo.Dim_PriceBand;
GO
CREATE VIEW dbo.Dim_PriceBand AS
SELECT * FROM (VALUES (1,'Under $10K'),(2,'$10K - $25K'),(3,'$25K - $50K'),(4,'$50K - $100K'),(5,'$100K+')) v(PriceBandKey, PriceBand);
GO

IF OBJECT_ID('dbo.Dim_MileageBand', 'V') IS NOT NULL DROP VIEW dbo.Dim_MileageBand;
GO
CREATE VIEW dbo.Dim_MileageBand AS
SELECT * FROM (VALUES (1,'Under 25K'),(2,'25K - 50K'),(3,'50K - 100K'),(4,'100K - 150K'),(5,'150K+')) v(MileageBandKey, MileageBand);
GO

-- 6) VALIDATION QUERY – must return the Truth Table numbers
SELECT
    COUNT(*)                                   AS TotalCars,          -- 188533
    COUNT(DISTINCT Brand)                      AS TotalBrands,        -- 58
    COUNT(DISTINCT Model)                      AS TotalModels,        -- 1913 (case-insensitive)
    AVG(CAST(Price AS FLOAT))                  AS AvgPrice,           -- 43878.02
    AVG(CAST(Mileage AS FLOAT))                AS AvgMileage,         -- 65705.30
    MAX(Price) AS MaxPrice, MIN(Price) AS MinPrice                     -- 2954083 / 2000
FROM dbo.vw_Stg_Cars;

-- Orphan check: all four must return 0
SELECT 'Vehicle'   AS Dim, COUNT(*) AS Orphans FROM dbo.Fact_UsedCars f LEFT JOIN dbo.Dim_Vehicle d    ON d.VehicleKey    = f.VehicleKey    WHERE d.VehicleKey    IS NULL
UNION ALL SELECT 'Year',      COUNT(*) FROM dbo.Fact_UsedCars f LEFT JOIN dbo.Dim_Year d       ON d.ModelYear     = f.ModelYear     WHERE d.ModelYear     IS NULL
UNION ALL SELECT 'Condition', COUNT(*) FROM dbo.Fact_UsedCars f LEFT JOIN dbo.Dim_Condition d  ON d.ConditionKey  = f.ConditionKey  WHERE d.ConditionKey  IS NULL
UNION ALL SELECT 'Powertrain',COUNT(*) FROM dbo.Fact_UsedCars f LEFT JOIN dbo.Dim_Powertrain d ON d.PowertrainKey = f.PowertrainKey WHERE d.PowertrainKey IS NULL;
