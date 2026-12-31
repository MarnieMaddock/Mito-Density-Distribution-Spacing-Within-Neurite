# Mito-Density-Distribution-Spacing-Within-Neurite

[![DOI](https://zenodo.org/badge/github/1270770463.svg)](https://doi.org/10.5281/zenodo.25820702)

An ImageJ/Fiji macro for quantifying mitochondrial distribution along neurites from fluorescence microscopy images.

The macro combines manual neurite tracing with automated mitochondrial segmentation to measure mitochondrial density, spacing, and coverage along individual neurites. Quality control images and ROI files are generated alongside summary output tables for downstream statistical analysis.

![Workflow](images/workflow.svg)

**Figure 1.** Overview of the mitochondrial neurite spacing workflow. Images are split into channels, neurites are manually traced, mitochondrial signals are straightened and segmented, and spacing metrics are calculated.

---

## Features

- Quantification of:
  - Mitochondrial count
  - Mitochondrial density (mitochondria per 100 μm neurite)
  - Mean centroid-to-centroid spacing
  - Median centroid-to-centroid spacing
  - Mean edge-to-edge spacing
  - Median edge-to-edge spacing
  - Mitochondrial coverage index
- Export of individual mitochondrial pair spacing measurements
- Generation of quality control overlays
- Automatic export of ROI files and segmentation masks

---

## Image Requirements

Images should contain four channels:

| Channel | Content |
|----------|----------|
| Nuclei | Nuclear stain |
| Mito | Mitochondrial signal |
| Membrane | Neurite tracing channel |
| TL | Transmitted light or optional channel |

Channel assignments can be modified during analysis.

### Supported formats

- `.tif`
- `.tiff`

Both single-plane and Z-stack images are supported.

---

## Analysis Workflow

### 1. Select image folder

Choose the folder containing the microscopy images.

### 2. Assign channels

Specify which image channels correspond to:

- Nuclei
- Mitochondria
- Membrane
- Transmitted light

### 3. Select Z-slices

For Z-stack images, inspect the stack and enter the slices to analyse.

Example:

```text
1,3,7,8
```

### 4. Configure analysis settings

Specify:

- Number of neurites to analyse per slice
- Minimum mitochondrial area
- Maximum mitochondrial area

### 5. Trace neurites

Draw a segmented or freehand line ROI along each neurite using the membrane channel.

### 6. Define neurite width

Enter the neurite width (μm) used for straightening.

### 7. Automated analysis

The macro will:

- Straighten the neurite
- Segment mitochondria
- Calculate spacing metrics
- Generate QC images
- Export results

---

## Output Structure

A new folder named:

```text
Mito_spacing_images/
```

is created within the selected directory.

```text
Mito_spacing_images/
├── Masks/
├── Straightened/
├── ROIs/
├── Overlays/
├── mito_neurite_spacing_summary.csv
└── mito_individual_spacing_results.csv
```

### Masks

Binary mitochondrial masks generated after segmentation.

### Straightened

Straightened mitochondrial images used for analysis.

### ROIs

Saved neurite and mitochondrial ROI files.

### Overlays

Quality control images showing detected mitochondria and spacing measurements.

---

## Output Tables

### mito_neurite_spacing_summary.csv

One row per neurite.

| Variable | Description |
|-----------|-------------|
| neurite_length_um | Length of traced neurite |
| neurite_width_um | Width used for straightening |
| mito_count | Number of segmented mitochondria |
| mean_centroid_intermito_um | Mean centroid-to-centroid spacing |
| median_centroid_intermito_um | Median centroid-to-centroid spacing |
| mean_edge_to_edge_um | Mean edge-to-edge spacing |
| median_edge_to_edge_um | Median edge-to-edge spacing |
| mito_density_per_100um | Mitochondria per 100 μm neurite |
| coverage_index | Fraction of neurite length occupied by mitochondria |

### mito_individual_spacing_results.csv

One row per adjacent mitochondrial pair.

| Variable | Description |
|-----------|-------------|
| mito_pair | Pair number |
| mito_1_centroid_um | Position of first mitochondrion |
| mito_2_centroid_um | Position of second mitochondrion |
| mito_1_right_edge_um | Right edge position of first mitochondrion |
| mito_2_left_edge_um | Left edge position of second mitochondrion |
| centroid_to_centroid_um | Distance between adjacent mitochondrial centroids |
| edge_to_edge_um | Distance between adjacent mitochondrial edges |

---

## Mitochondrial Coverage Index

The coverage index quantifies the proportion of neurite length occupied by mitochondrial signal.

Following segmentation, each column of the straightened neurite image is examined. Columns containing at least one mitochondrial pixel are considered occupied.

```text
Coverage Index = Occupied Columns / Total Columns
```

Values range from:

- **0** = no mitochondrial occupancy
- **1** = continuous mitochondrial coverage along the entire neurite

---

## Installation

1. Download the `.ijm` macro file.
2. Open Fiji.
3. Navigate to:

```text
Plugins → Macros → Run...
```

4. Select the macro file.
5. Follow the on-screen prompts.

---

## Citation

Image analysis was performed using a custom Fiji/ImageJ macro (Maddock, 2026), with source code and documentation available on GitHub and the archived software available through Zenodo https://doi.org/10.5281/zenodo.25820702.
