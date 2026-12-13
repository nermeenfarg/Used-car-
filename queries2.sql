/* =====================================================================
   Input    : raw.csv  (original "Used Cars.csv", 188,533 rows)
   Output   : table dbo.used_cars_clean (same rows, cleaned + derived columns)
   No rows are deleted. Suspicious rows are FLAGGED in quality_flags.

   ===================================================================== */

SET NOCOUNT ON;
GO

/* ---------- load the CSV as text ---------------------------- */
DROP TABLE IF EXISTS dbo.raw;
CREATE TABLE dbo.raw (
    id          NVARCHAR(50),
    brand       NVARCHAR(200),
    model       NVARCHAR(400),
    model_year  NVARCHAR(50),
    milage      NVARCHAR(50),
    fuel_type   NVARCHAR(100),
    engine      NVARCHAR(400),
    transmission NVARCHAR(400),
    ext_col     NVARCHAR(400),
    int_col     NVARCHAR(400),
    accident    NVARCHAR(200),
    clean_title NVARCHAR(100),
    price       NVARCHAR(50)
);

BULK INSERT dbo.raw
FROM 'D:\DEPI\2 - Depi Final Project\1\raw.csv'
WITH (FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a', CODEPAGE = '65001', TABLOCK);
GO

/* ---------- text helper ------------------------------------- */
-- trim, collapse repeated spaces, placeholders ('–', 'not supported', empty) -> NULL
CREATE OR ALTER FUNCTION dbo.clean_txt (@s NVARCHAR(400))
RETURNS NVARCHAR(400)
AS
BEGIN
    DECLARE @t NVARCHAR(400) = LTRIM(RTRIM(@s));
    SET @t = REPLACE(REPLACE(REPLACE(@t, '  ', ' ' + CHAR(1)), CHAR(1) + ' ', ''), CHAR(1), '');
    RETURN CASE WHEN @t IS NULL OR @t = ''              THEN NULL
                WHEN @t NOT LIKE '%[a-zA-Z0-9]%'        THEN NULL
                WHEN @t = 'not supported'               THEN NULL
                ELSE @t END;
END;
GO

/* ---------- typed + trimmed staging -------------------------- */
DROP TABLE IF EXISTS dbo.uc_stg;
SELECT
    TRY_CAST(id AS INT)           AS id,
    dbo.clean_txt(brand)          AS brand_raw,
    dbo.clean_txt(model)          AS model_raw,
    TRY_CAST(model_year AS INT)   AS model_year,
    TRY_CAST(milage AS INT)       AS mileage,
    dbo.clean_txt(fuel_type)      AS fuel_type_raw,
    dbo.clean_txt(engine)         AS engine,
    dbo.clean_txt(transmission)   AS transmission_raw,
    dbo.clean_txt(ext_col)        AS ext_col,
    dbo.clean_txt(int_col)        AS int_col,
    dbo.clean_txt(accident)       AS accident_raw,
    dbo.clean_txt(clean_title)    AS clean_title_raw,
    TRY_CAST(price AS INT)        AS price
INTO dbo.uc_stg
FROM dbo.raw;
GO

/* ---------- brand / model repair ----------------------------- */
-- Multi-word brands were cut at the first space ("Land" + "Rover Range Rover ...")
DROP TABLE IF EXISTS dbo.uc_stg2;
SELECT s.*,
    CASE
        WHEN brand_raw = 'Land'  AND model_raw LIKE 'Rover %'   THEN 'Land Rover'
        WHEN brand_raw = 'Alfa'  AND model_raw LIKE 'Romeo %'   THEN 'Alfa Romeo'
        WHEN brand_raw = 'Aston' AND model_raw LIKE 'Martin %'  THEN 'Aston Martin'
        WHEN brand_raw = 'Aston' AND model_raw LIKE 'Huracan%'  THEN 'Lamborghini'
        WHEN brand_raw = 'Aston' AND model_raw LIKE 'Bentayga%' THEN 'Bentley'
        WHEN brand_raw = 'Aston' AND model_raw LIKE '911%'      THEN 'Porsche'
        ELSE brand_raw
    END AS brand,
    CASE
        WHEN brand_raw = 'Land'  AND model_raw LIKE 'Rover %'   THEN SUBSTRING(model_raw, 7, 400)
        WHEN brand_raw = 'Alfa'  AND model_raw LIKE 'Romeo %'   THEN SUBSTRING(model_raw, 7, 400)
        WHEN brand_raw = 'Aston' AND model_raw LIKE 'Martin %'  THEN SUBSTRING(model_raw, 8, 400)
        ELSE model_raw
    END AS model
INTO dbo.uc_stg2
FROM dbo.uc_stg s;
GO

/* ---------- colour groups ------------------------------------ */
-- The first colour word found in the text wins ("Diesel Gray / Black" -> Gray).
DROP TABLE IF EXISTS dbo.uc_color_kw;
CREATE TABLE dbo.uc_color_kw (color VARCHAR(10) NOT NULL, kw VARCHAR(30) NOT NULL);

INSERT INTO dbo.uc_color_kw (color, kw)
SELECT c.color, s.value
FROM (VALUES
    ('Black',  'black,blk,ebony,onyx,jet,noir,nero,obsidian,raven,caviar,beluga'),
    ('White',  'white,pearl,snow,frost,polar,alpine,bianco,ceramic'),
    ('Gray',   'gray,grey,graphite,charcoal,granite,gunmetal,slate,ash,steel,titanium,anthracite,magnetic,tungsten,pewter,shale,graystone'),
    ('Silver', 'silver,platinum,sterling,iridium,quicksilver'),
    ('Blue',   'blue,blu,navy,azure,denim,sapphire,cobalt,cyan,aqua'),
    ('Red',    'red,maroon,burgundy,crimson,ruby,rosso,scarlet,cherry,garnet,cardinal,hotspur'),
    ('Green',  'green,olive,emerald,forest,lime,sage,moss'),
    ('Brown',  'brown,bronze,copper,chestnut,mocha,espresso,saddle,cognac,walnut,chocolate,java,coffee'),
    ('Beige',  'beige,tan,cream,ivory,sand,sandstone,champagne,parchment,stone,camel,ecru,linen,almond,macchiato,oyster,cashmere,latte'),
    ('Gold',   'gold'),
    ('Orange', 'orange,tangerine,amber'),
    ('Yellow', 'yellow,lemon'),
    ('Purple', 'purple,violet,plum,lavender,amethyst'),
    ('Pink',   'pink')
) AS c(color, kws)
CROSS APPLY STRING_SPLIT(c.kws, ',') AS s;

DROP TABLE IF EXISTS dbo.uc_color_map;
WITH vals AS (
    SELECT ext_col AS c FROM dbo.uc_stg2 WHERE ext_col IS NOT NULL
    UNION
    SELECT int_col      FROM dbo.uc_stg2 WHERE int_col IS NOT NULL
),
norm AS (
    SELECT c,
           ' ' + REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(LOWER(c),
                 '/', ' '), '-', ' '), ',', ' '), '(', ' '), ')', ' '), '.', ' '), '&', ' ') + ' ' AS padded
    FROM vals
),
hits AS (
    SELECT n.c, k.color, CHARINDEX(' ' + k.kw + ' ', n.padded) AS pos
    FROM norm n
    JOIN dbo.uc_color_kw k ON n.padded LIKE '% ' + k.kw + ' %'
),
best AS (
    SELECT c, color, ROW_NUMBER() OVER (PARTITION BY c ORDER BY pos, color) AS rn
    FROM hits
)
SELECT v.c AS raw_color, COALESCE(b.color, 'Other') AS color_group
INTO dbo.uc_color_map
FROM vals v
LEFT JOIN best b ON b.c = v.c AND b.rn = 1;
GO

/* ---------- parse engine text (on the ~1,100 distinct values) - */
DROP TABLE IF EXISTS dbo.uc_engine_map;
SELECT DISTINCT engine
INTO dbo.uc_engine_map
FROM dbo.uc_stg2
WHERE engine IS NOT NULL;

ALTER TABLE dbo.uc_engine_map ADD
    horsepower        DECIMAL(8,2) NULL,
    displacement_l    DECIMAL(5,2) NULL,
    cylinders         INT          NULL,
    is_turbo          BIT          NULL,
    eng_electric_text BIT          NULL,
    eng_hybrid_text   BIT          NULL;
GO

DROP TABLE IF EXISTS dbo.uc_engine_tok;
SELECT m.engine,
       CAST(j.[key] AS INT)          AS idx,
       CAST(j.value AS NVARCHAR(400)) AS tok
INTO dbo.uc_engine_tok
FROM dbo.uc_engine_map m
CROSS APPLY OPENJSON('["' + REPLACE(STRING_ESCAPE(m.engine, 'json'), ' ', '","') + '"]') AS j;
GO

UPDATE m SET horsepower = x.v
FROM dbo.uc_engine_map m
CROSS APPLY (
    SELECT TOP 1 TRY_CAST(LEFT(t.tok, IIF(LEN(t.tok) > 2, LEN(t.tok) - 2, 0)) AS DECIMAL(8,2)) AS v
    FROM dbo.uc_engine_tok t
    WHERE t.engine = m.engine
      AND t.tok LIKE '[0-9]%HP'
      AND TRY_CAST(LEFT(t.tok, IIF(LEN(t.tok) > 2, LEN(t.tok) - 2, 0)) AS DECIMAL(8,2)) IS NOT NULL
    ORDER BY t.idx
) x;

UPDATE m SET displacement_l = x.v
FROM dbo.uc_engine_map m
CROSS APPLY (
    SELECT TOP 1 q.v
    FROM (
        SELECT t.idx, TRY_CAST(LEFT(t.tok, IIF(LEN(t.tok) > 1, LEN(t.tok) - 1, 0)) AS DECIMAL(5,2)) AS v
        FROM dbo.uc_engine_tok t
        WHERE t.engine = m.engine AND t.tok LIKE '[0-9]%L'
        UNION ALL
        SELECT t.idx, TRY_CAST(t.tok AS DECIMAL(5,2))
        FROM dbo.uc_engine_tok t
        JOIN dbo.uc_engine_tok n ON n.engine = t.engine AND n.idx = t.idx + 1
                                AND (n.tok IN ('Liter', 'L') OR n.tok LIKE 'L/%')
        WHERE t.engine = m.engine AND t.tok LIKE '[0-9]%'
    ) q
    WHERE q.v IS NOT NULL
    ORDER BY q.idx
) x;

UPDATE m SET cylinders = COALESCE(a.v, b.v, c.v)
FROM dbo.uc_engine_map m
OUTER APPLY (
    SELECT TOP 1 TRY_CAST(SUBSTRING(t.tok, PATINDEX('%[0-9]%', t.tok), 10) AS INT) AS v
    FROM dbo.uc_engine_tok t
    JOIN dbo.uc_engine_tok n ON n.engine = t.engine AND n.idx = t.idx + 1 AND n.tok LIKE 'Cylinder%'
    WHERE t.engine = m.engine AND t.tok LIKE '%[0-9]'
    ORDER BY t.idx
) a
OUTER APPLY (
    SELECT TOP 1 TRY_CAST(SUBSTRING(t.tok, 2, 2) AS INT) AS v
    FROM dbo.uc_engine_tok t
    WHERE t.engine = m.engine
      AND (t.tok COLLATE Latin1_General_CS_AS LIKE '[VIHW][0-9]'
        OR t.tok COLLATE Latin1_General_CS_AS LIKE '[VIHW][0-9][0-9]')
    ORDER BY t.idx
) b
OUTER APPLY (
    SELECT TOP 1 TRY_CAST(NULLIF(n.tok, '') AS INT) AS v
    FROM dbo.uc_engine_tok t
    JOIN dbo.uc_engine_tok n ON n.engine = t.engine AND n.idx = t.idx + 1
    WHERE t.engine = m.engine AND t.tok = 'Straight'
    ORDER BY t.idx
) c;

UPDATE dbo.uc_engine_map SET
    is_turbo = CASE WHEN engine LIKE '%turbo%' THEN 1 ELSE 0 END,
    eng_electric_text = CASE WHEN engine LIKE '%electric%' OR engine LIKE '%motor%'
                               OR engine LIKE '%battery%'  OR engine LIKE '%kW%'
                               OR engine LIKE '%[0-9]Ah%'  OR engine LIKE '%[0-9] Ah%'
                             THEN 1 ELSE 0 END,
    eng_hybrid_text   = CASE WHEN engine LIKE '%hybrid%' THEN 1 ELSE 0 END;
GO

/* ---------- parse transmission text (distinct values) -------- */
DROP TABLE IF EXISTS dbo.uc_trans_map;
SELECT DISTINCT transmission_raw
INTO dbo.uc_trans_map
FROM dbo.uc_stg2
WHERE transmission_raw IS NOT NULL;

ALTER TABLE dbo.uc_trans_map ADD
    transmission      NVARCHAR(400) NULL,
    transmission_type VARCHAR(20)   NULL,
    gears             INT           NULL;
GO

UPDATE dbo.uc_trans_map
SET transmission = CASE WHEN transmission_raw IN ('2', 'F', 'SCHEDULED FOR OR IN PRODUCTION', 'Transmission Overdrive Switch')
                        THEN NULL ELSE transmission_raw END;

UPDATE dbo.uc_trans_map
SET transmission_type =
    CASE
        WHEN transmission IS NULL                                            THEN 'Unknown'
        WHEN transmission LIKE '%CVT%' OR transmission = 'Variable'          THEN 'CVT'
        WHEN transmission LIKE '%DCT%' OR transmission LIKE '%dual clutch%'  THEN 'Dual-Clutch'
        WHEN transmission LIKE '%At/Mt%'                                     THEN 'Unknown'   -- ambiguous
        WHEN transmission LIKE 'Single-Speed%'                               THEN 'Single-Speed'
        WHEN transmission LIKE '%M/T%' OR transmission LIKE '%manual%'
             OR (' ' + transmission + ' ') LIKE '% MT %'                     THEN 'Manual'
        WHEN transmission LIKE '%A/T%' OR transmission LIKE '%automatic%'
             OR transmission LIKE '%dual shift%'
             OR (' ' + transmission + ' ') LIKE '% AT %'                     THEN 'Automatic'
        ELSE 'Unknown'
    END;

UPDATE m SET gears = COALESCE(
        CASE WHEN g.p > 0
             THEN TRY_CAST(SUBSTRING(m.transmission, g.start_pos, g.p - g.start_pos + 1) AS INT) END,
        CASE WHEN m.transmission LIKE 'Single-Speed%' THEN 1 END)
FROM dbo.uc_trans_map m
CROSS APPLY (SELECT PATINDEX('%[0-9]-Speed%', m.transmission) AS p1,
                    PATINDEX('%[0-9] Speed%', m.transmission) AS p2) a
CROSS APPLY (SELECT CASE WHEN a.p1 = 0 THEN a.p2
                         WHEN a.p2 = 0 THEN a.p1
                         WHEN a.p1 < a.p2 THEN a.p1 ELSE a.p2 END AS p) b
CROSS APPLY (SELECT b.p AS p,
                    CASE WHEN b.p > 1 AND SUBSTRING(m.transmission, b.p - 1, 1) LIKE '[0-9]'
                         THEN b.p - 1 ELSE b.p END AS start_pos) g;
GO

/* ---------- per-model price fences on log(price) --------------- */
DROP TABLE IF EXISTS dbo.uc_model_price_stats;
SELECT DISTINCT brand, model, n, q1, q3
INTO dbo.uc_model_price_stats
FROM (
    SELECT brand, model,
           COUNT(*) OVER (PARTITION BY brand, model) AS n,
           PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY CASE WHEN price > 0 THEN LOG(CAST(price AS FLOAT)) END)
               OVER (PARTITION BY brand, model) AS q1,
           PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY CASE WHEN price > 0 THEN LOG(CAST(price AS FLOAT)) END)
               OVER (PARTITION BY brand, model) AS q3
    FROM dbo.uc_stg2
) x;
GO

/* ---------- final clean table ---------------------------------- */
DROP TABLE IF EXISTS dbo.used_cars_clean;
SELECT
    s.id,
    s.brand,
    s.model,
    s.model_year,
    s.mileage,
    CASE WHEN ev.is_electric = 1 THEN 'Electric'
         ELSE COALESCE(s.fuel_type_raw, 'Unknown') END        AS fuel_type,
    s.engine,
    e.horsepower,
    e.displacement_l                                          AS engine_displacement_l,
    e.cylinders,
    CAST(ev.is_electric AS BIT)                               AS is_electric,
    CAST(COALESCE(e.is_turbo, 0) AS BIT)                      AS is_turbo,
    t.transmission,
    COALESCE(t.transmission_type, 'Unknown')                  AS transmission_type,
    t.gears,
    s.ext_col,
    ce.color_group                                            AS ext_color_group,
    s.int_col,
    ci.color_group                                            AS int_color_group,
    CASE WHEN s.accident_raw = 'None reported'  THEN 'No'
         WHEN s.accident_raw LIKE 'At least 1%' THEN 'Yes'
         ELSE 'Unknown' END                                   AS accident,
    COALESCE(s.clean_title_raw, 'Unknown')                    AS clean_title,
    s.price,
    NULLIF(CONCAT_WS(';',
        CASE WHEN p.n >= 20 AND s.price > 0
              AND (LOG(CAST(s.price AS FLOAT)) > p.q3 + 3 * (p.q3 - p.q1)
                OR LOG(CAST(s.price AS FLOAT)) < p.q1 - 3 * (p.q3 - p.q1)) THEN 'price_outlier' END,
        CASE WHEN s.mileage > 300000                              THEN 'mileage_over_300k' END,
        CASE WHEN s.model_year >= 2023 AND s.mileage >= 100000    THEN 'new_car_high_mileage' END,
        CASE WHEN s.brand IN ('Land', 'Alfa', 'Aston')            THEN 'brand_model_mismatch' END
    ), '')                                                    AS quality_flags
INTO dbo.used_cars_clean
FROM dbo.uc_stg2 s
LEFT JOIN dbo.uc_engine_map  e  ON e.engine = s.engine
LEFT JOIN dbo.uc_trans_map   t  ON t.transmission_raw = s.transmission_raw
LEFT JOIN dbo.uc_color_map   ce ON ce.raw_color = s.ext_col
LEFT JOIN dbo.uc_color_map   ci ON ci.raw_color = s.int_col
LEFT JOIN dbo.uc_model_price_stats p ON p.brand = s.brand AND p.model = s.model
CROSS APPLY (
    SELECT CASE WHEN COALESCE(e.eng_electric_text, 0) = 1
                 AND e.displacement_l IS NULL
                 AND COALESCE(e.eng_hybrid_text, 0) = 0
                 AND COALESCE(s.fuel_type_raw, '') NOT LIKE '%hybrid%'
                THEN 1 ELSE 0 END AS is_electric
) ev;
GO

/* ---------- quick checks ----------- */
SELECT COUNT(*) AS total_rows,
       SUM(CASE WHEN quality_flags IS NOT NULL THEN 1 ELSE 0 END) AS flagged_rows
FROM dbo.used_cars_clean;

SELECT TOP 20 * FROM dbo.used_cars_clean ORDER BY id;
