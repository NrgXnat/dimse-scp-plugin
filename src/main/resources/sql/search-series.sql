-- Search for series in a project (DIMSE C-FIND at SERIES level).
-- Parameters: :projectId, :studyUid
-- Scoped from the project's own and shared-in experiments, which are
-- indexed by project, so the planner can reach the session by id:
-- xnat_imagesessiondata.uid has no index, and a lookup by UID alone
-- reads every session on the site.
WITH project_experiments AS (
    SELECT e.id AS experiment_id
    FROM xnat_experimentdata e
    WHERE e.project = :projectId
    UNION
    SELECT es.sharing_share_xnat_experimentda_id
    FROM xnat_experimentdata_share es
    WHERE es.project = :projectId
)
SELECT sc.uid AS series_uid,
       sc.modality,
       sc.id AS scan_id,
       sc.series_description,
       COALESCE(ar_counts.file_count, 0) AS file_count
FROM project_experiments pe
JOIN xnat_imagesessiondata i
  ON i.id = pe.experiment_id
JOIN xnat_imagescandata sc
  ON sc.image_session_id = i.id
-- Per-scan count, correlated with sc so only this study's scans are read.
LEFT JOIN LATERAL (
    SELECT SUM(ar.file_count) AS file_count
    FROM xnat_abstractresource ar
    LEFT JOIN xnat_resource r
      ON r.xnat_abstractresource_id = ar.xnat_abstractresource_id
    WHERE ar.xnat_imagescandata_xnat_imagescandata_id = sc.xnat_imagescandata_id
      -- DICOM resource rule: keep in step with CatalogEntryUtils.isDicomResource
      AND LOWER(CONCAT_WS(' ', ar.label, r.format, r.content)) LIKE ANY (ARRAY['%dicom%', '%secondary%'])
) ar_counts ON TRUE
-- Filters appended by DimseDataAccess.addSeriesFilters bind to this WHERE.
WHERE i.uid = :studyUid
