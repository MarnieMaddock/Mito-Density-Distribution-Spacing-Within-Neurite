// ============================================================================
// Mitochondrial Spacing Within Neurites
// ============================================================================
//
// Description:
// Semi-automated Fiji macro for quantifying mitochondrial distribution
// along neurites from fluorescence microscopy images.
//
// Outputs:
// - Straightened neurite images
// - Binary mitochondrial masks
// - Neurite and mitochondrial ROIs
// - QC spacing overlays
// - Neurite-level summary CSV
// - Individual mitochondrial pair spacing CSV
//
// Author:
// Marnie Maddock (mlm715@uowmail.edu.au)
// University of Wollongong
//
// Date:
// 2026-06-16


// License:
// MIT License

// ============================================================================
// Images are expected to contain four channels:
// nuclei, mitochondria, membrane stain, and transmitted light.
// Users can modify the channel assignments to match their
// microscope acquisition settings. Default assignments assume:
//
// C1 = Nuclei
// C2 = Mitochondria
// C3 = Membrane stain
// C4 = Transmitted light (TL)

// Ask user to select the folder containing input images
dir1 = getDirectory("Choose source folder");

// Create a main output folder within the selected directory
resultsDir = dir1 + "Mito_spacing_images" + File.separator;
File.makeDirectory(resultsDir);

dir2 = resultsDir;
// Define subfolders for different output types
maskDir = dir2 + "Masks" + File.separator;               // Binary mitochondrial masks
straightDir = dir2 + "Straightened" + File.separator;    // Straightened neurite images
roiDir = dir2 + "ROIs" + File.separator;                 // Saved neurite and mitochondrial ROIs
overlayDir = dir2 + "Overlays" + File.separator;         // QC overlays showing detected mitochondria and spacing measurements

// Create output directories if they do not already exist
File.makeDirectory(maskDir);
File.makeDirectory(straightDir);
File.makeDirectory(roiDir);
File.makeDirectory(overlayDir);

// Create neurite-level summary output file
// CSV containing one row per analysed neurite.
// Reports neurite morphology and mitochondrial distribution metrics.
summaryPath = dir2 + "mito_neurite_spacing_summary.csv";

File.saveString(
    "image,slice,neurite_id,neurite_length_um,neurite_width_um,mito_count,mean_centroid_intermito_um,median_centroid_intermito_um,mean_edge_to_edge_um,median_edge_to_edge_um,mito_density_per_100um,coverage_index\n",
    summaryPath
);

// Create individual mitochondria pair output file
// CSV containing measurements for every adjacent mitochondrial pair
// within each neurite. Useful for downstream distribution analyses
// and visualisation of spacing patterns.
individualPath = dir2 + "mito_individual_spacing_results.csv";

File.saveString(
    "image,slice,neurite_id,mito_pair,mito_1_centroid_um,mito_2_centroid_um,mito_1_right_edge_um,mito_2_left_edge_um,centroid_to_centroid_um,edge_to_edge_um\n",
    individualPath
);

// -------------------------
// Run analysis
// -------------------------

// Process all compatible image files in the selected folder.
// Each image is analysed individually and results are exported
// to the output directories and CSV files defined above.
processFolder(dir1);

// Process folder
function processFolder(dir1) {

    list = getFileList(dir1);
    list = Array.sort(list);

    for (i = 0; i < list.length; i++) {

        if (endsWith(list[i], ".tif") || endsWith(list[i], ".tiff")) {
            processFile(dir1, dir2, list[i]);
        }
    }
}


// -------------------------
// Process one image
// -------------------------
// Opens one image, separates the channels, collects image calibration
// information, and asks the user which Z-slices and neurite settings
// should be used for analysis.
function processFile(dir1, dir2, file) {
	// Open the current image file
    open(dir1 + File.separator + file);
    print("Processing: " + dir1 + File.separator + file);

    title = getTitle();
    // Ask user which channels correspond to each image type
	Dialog.create("Assign channels");
	Dialog.addNumber("Nuclei channel", 1);
	Dialog.addNumber("Mitochondria channel", 2);
	Dialog.addNumber("Membrane channel", 3);
	Dialog.addNumber("Transmitted light (TL) channel", 4);
	Dialog.show();
	
	nucChannel = Dialog.getNumber();
	mitoChannel = Dialog.getNumber();
	memChannel = Dialog.getNumber();
	tlChannel = Dialog.getNumber();
	
	// Split the multi-channel image into separate channel windows
    run("Split Channels");
	    
	// Rename channels according to user selection
	
	selectWindow("C" + nucChannel + "-" + title);
	rename("Nuclei");
	
	selectWindow("C" + mitoChannel + "-" + title);
	rename("Mito_raw");
	
	selectWindow("C" + memChannel + "-" + title);
	rename("Membrane_raw");
	
	selectWindow("C" + tlChannel + "-" + title);
	rename("TL");
	// Use the mitochondrial channel to retrieve stack dimensions
    // and pixel calibration information
    selectWindow("Mito_raw");
    getDimensions(w, h, c, s, f);
    getPixelSize(unit, pixelWidth, pixelHeight);
	
	// Default to analysing slice 1 if the image is not a Z-stack
    slicesToKeep = "1";
	
	// If the image contains multiple Z-slices, allow the user to inspect
    // the stack and manually choose which slices should be analysed
    if (s > 1) {

        selectWindow("Mito_raw");
        setSlice(1);

        waitForUser(
            "Inspect Z-stack",
            "Image: " + title + "\n\n" +
            "Use the Z-slider to inspect the stack.\n" +
            "Write down the slices you want to analyse.\n\n" +
            "Example: 1,3,7,8\n\n" +
            "Click OK when ready."
        );
		// Ask the user to enter the selected Z-slices as a comma-separated list
        Dialog.create("Select Z slices for " + title);
        Dialog.addMessage("Total slices: " + s);
        Dialog.addString("Slices to analyse", "");
        Dialog.show();

        slicesToKeep = Dialog.getString();
        
		 // If no slice list is entered, analyse the slice currently displayed
        if (slicesToKeep == "") {
            slicesToKeep = "" + getSliceNumber();
        }
    }
	 // Convert the comma-separated slice list into an array
    sliceList = split(slicesToKeep, ",");
	 // Ask the user for analysis settings to apply to the selected slices
    Dialog.create("Neurite measurement settings");
    Dialog.addNumber("Number of neurites per selected slice", 3);
    Dialog.addNumber("Minimum mito area, um^2", 0.03);
    Dialog.addNumber("Maximum mito area, um^2", 999999);
    Dialog.show();
	// Store user-defined neurite and mitochondrial segmentation settings
    nNeurites = Dialog.getNumber();
    minMitoArea = Dialog.getNumber();
    maxMitoArea = Dialog.getNumber();

	// Loop through each user-selected Z-slice
    for (sl = 0; sl < sliceList.length; sl++) {
 		// Convert the selected slice number from text to an integer
        sliceNum = parseInt(sliceList[sl]);
		 // Duplicate the selected membrane slice for neurite tracing
        selectWindow("Membrane_raw");
        setSlice(sliceNum);
        run("Duplicate...", "title=Membrane_slice_" + sliceNum);
		 // Enhance the membrane image to make neurites easier to trace
        selectWindow("Membrane_slice_" + sliceNum);
        run("Enhance Contrast", "saturated=0.35");
        run("Brightness/Contrast...");
		// Pause so the user can manually adjust display settings before tracing
        waitForUser(
            "Adjust membrane image",
            "Adjust brightness/contrast for neurite tracing if needed.\n\n" +
            "Click OK when ready."
        );
		// Duplicate the matching mitochondrial slice for downstream analysis
        selectWindow("Mito_raw");
        setSlice(sliceNum);
        run("Duplicate...", "title=Mito_slice_" + sliceNum);
		
		 // Loop through the number of neurites specified by the user
        for (neuriteID = 1; neuriteID <= nNeurites; neuriteID++) {
			// Return to the membrane image for manual neurite tracing
            selectWindow("Membrane_slice_" + sliceNum);
            setTool("polyline");
			// Ask the user to draw a line ROI along the current neurite
            waitForUser(
                "Draw neurite ROI",
                "Draw a segmented/freehand line ROI along neurite " + neuriteID + ".\n\n" +
                "Then click OK."
            );
			// If no ROI was drawn, skip this neurite and continue to the next one
            if (selectionType() == -1) {
                print("No neurite ROI selected. Skipping neurite " + neuriteID);
                continue;
            }
			// Store the traced neurite ROI in the ROI Manager
            roiManager("Reset");
            roiManager("Add");
			// Save the neurite ROI for quality control and re-analysis if needed
            roiManager("Save",
                roiDir + file +
                "_slice" + sliceNum +
                "_neurite" + neuriteID +
                "_neuriteROI.zip"
            );
			 // Measure the traced ROI to obtain calibrated neurite length
            run("Measure");
            neuriteLengthUm = getResult("Length", nResults - 1);
			 // Close the Results window to prevent measurements accumulating
            if (isOpen("Results")) {
                close("Results");
            }
			// Ask the user to define the width used to straighten the neurite
            Dialog.create("Neurite width");
            Dialog.addNumber("Neurite width to straighten, um", 2.0);
            Dialog.show();

            neuriteWidthUm = Dialog.getNumber();
			  // Convert user-defined neurite width from micrometres to pixels
            lineWidthPixels = round(neuriteWidthUm / pixelWidth);
			 // Ensure the straighten width is at least 1 pixel
            if (lineWidthPixels < 1) {
                lineWidthPixels = 1;
            }
			// Apply the same traced neurite ROI to the mitochondrial image
            selectWindow("Mito_slice_" + sliceNum);
            roiManager("Select", 0);
			// Straighten the mitochondrial channel along the traced neurite path
            run("Straighten...", "line=" + lineWidthPixels);
			// Rename and record the straightened mitochondrial image
            straightName = "Mito_straightened_slice" + sliceNum + "_neurite" + neuriteID;
            rename(straightName);

            straightID = getImageID();
			// Save the straightened mitochondrial image
            saveAs("Tiff",
                straightDir + file +
                "_slice" + sliceNum +
                "_neurite" + neuriteID +
                "_mito_straightened.tif"
            );
			// Record dimensions and pixel calibration of the straightened image
            selectImage(straightID);
            getDimensions(sw, sh, sc, ss, sf);
            getPixelSize(unit2, pxW2, pxH2);

            // Make binary mito mask
            run("Duplicate...", "title=Mito_mask");
            maskID = getImageID();
			// Enhance local contrast to improve mitochondrial segmentation
            run("Enhance Local Contrast (CLAHE)",
                "blocksize=127 histogram=256 maximum=3 mask=*None* fast_(less_accurate)"
            );
			 // Threshold mitochondria and convert the image to a binary mask
            setAutoThreshold("Otsu dark");
            run("Convert to Mask");
			
			// Threshold mitochondria and convert the image to a binary mask
            saveAs("Tiff",
                maskDir + file +
                "_slice" + sliceNum +
                "_neurite" + neuriteID +
                "_mito_mask.tif"
            );
			// Calculate the fraction of neurite length occupied by mitochondria
            coverageIndex = getCoverageIndex(sw, sh);
			 // Define measurements to extract from each segmented mitochondrial object
            run("Set Measurements...", "area centroid bounding fit shape redirect=None decimal=3");
			// Clear existing ROIs before detecting mitochondria
            roiManager("Reset");
			 // Detect individual mitochondrial objects within the specified size range
            run("Analyze Particles...",
                "size=" + minMitoArea + "-" + maxMitoArea +
                " show=Nothing display clear include add"
            );
			// Count the number of detected mitochondrial objects
            mitoCount = roiManager("count");
			 // Save mitochondrial ROIs if at least one object was detected
            if (mitoCount > 0) {
                roiManager("Save",
                    roiDir + file +
                    "_slice" + sliceNum +
                    "_neurite" + neuriteID +
                    "_mitoROIs.zip"
                );
            }
			
			 // Create arrays to store mitochondrial centroid and edge positions in micrometres
            xCentresUm = newArray(mitoCount);
            xLeftUm = newArray(mitoCount);
            xRightUm = newArray(mitoCount);
			// Create arrays to store the same positions in pixels for QC overlay drawing
            xCentresPx = newArray(mitoCount);
            xLeftPx = newArray(mitoCount);
            xRightPx = newArray(mitoCount);
			// Extract the centroid, left edge, and right edge position of each mitochondrion
            for (r = 0; r < mitoCount; r++) {

                xCentresUm[r] = getResult("X", r);
                xLeftUm[r] = getResult("BX", r);
                xRightUm[r] = getResult("BX", r) + getResult("Width", r);

                xCentresPx[r] = xCentresUm[r] / pxW2;
                xLeftPx[r] = xLeftUm[r] / pxW2;
                xRightPx[r] = xRightUm[r] / pxW2;
            }

             // Sort mitochondria from left to right along the straightened neurite axis
            for (a = 0; a < mitoCount - 1; a++) {
                for (b = a + 1; b < mitoCount; b++) {

                    if (xCentresUm[b] < xCentresUm[a]) {
						// Swap centroid positions in micrometres
                        temp = xCentresUm[a];
                        xCentresUm[a] = xCentresUm[b];
                        xCentresUm[b] = temp;
						// Swap left edge positions in micrometres
                        temp = xLeftUm[a];
                        xLeftUm[a] = xLeftUm[b];
                        xLeftUm[b] = temp;
						// Reorder right-edge coordinates to match the newly sorted
						// mitochondrial order along the neurite
                        temp = xRightUm[a];
                        xRightUm[a] = xRightUm[b];
                        xRightUm[b] = temp;
						// Reorder centroid pixel coordinates
                        temp = xCentresPx[a];
                        xCentresPx[a] = xCentresPx[b];
                        xCentresPx[b] = temp;
						// Reorder left-edge pixel coordinates
                        temp = xLeftPx[a];
                        xLeftPx[a] = xLeftPx[b];
                        xLeftPx[b] = temp;
						// Reorder right-edge pixel coordinates
                        temp = xRightPx[a];
                        xRightPx[a] = xRightPx[b];
                        xRightPx[b] = temp;
                    }
                }
            }
            
            // Initialise spacing metrics as NaN.
            // These remain NaN if fewer than two mitochondria are detected.
            meanCentroidInterMitoUm = NaN;
            medianCentroidInterMitoUm = NaN;
            meanEdgeToEdgeUm = NaN;
            medianEdgeToEdgeUm = NaN;
			
			 // Calculate spacing only when at least two mitochondria are detected
            if (mitoCount > 1) {
				// Arrays store distances between adjacent mitochondrial pairs
                centroidDists = newArray(mitoCount - 1);
                edgeDists = newArray(mitoCount - 1);
                
                 // Calculate centroid-to-centroid and edge-to-edge distances
                // for each adjacent mitochondrial pair
                for (d = 1; d < mitoCount; d++) {
				    centroidDists[d - 1] = xCentresUm[d] - xCentresUm[d - 1];
				    edgeGap = xLeftUm[d] - xRightUm[d - 1];
					// If adjacent mitochondrial objects overlap along the x-axis,
                    // record the edge-to-edge gap as zero
				    if (edgeGap < 0) {
				        edgeGap = 0;
				    }
				
				    edgeDists[d - 1] = edgeGap;
				 // Write individual adjacent-pair measurements to CSV
				    pairRow = file + "," +
				              sliceNum + "," +
				              neuriteID + "," +
				              d + "," +
				              xCentresUm[d - 1] + "," +
				              xCentresUm[d] + "," +
				              xRightUm[d - 1] + "," +
				              xLeftUm[d] + "," +
				              centroidDists[d - 1] + "," +
				              edgeDists[d - 1] + "\n";
				
				    File.append(pairRow, individualPath);
				}

				// Sort distance arrays so median spacing can be calculated
                Array.sort(centroidDists);
                Array.sort(edgeDists);
				 // Initialise totals for mean spacing calculations
                totalCentroidDist = 0;
                totalEdgeDist = 0;
				// Sum all adjacent-pair distances
                for (d = 0; d < centroidDists.length; d++) {
                    totalCentroidDist += centroidDists[d];
                    totalEdgeDist += edgeDists[d];
                }
				// Calculate mean centroid-to-centroid and edge-to-edge spacing
                meanCentroidInterMitoUm = totalCentroidDist / centroidDists.length;
                meanEdgeToEdgeUm = totalEdgeDist / edgeDists.length;
				// Identify the midpoint of the sorted distance arrays
                mid = floor(centroidDists.length / 2);

				// Calculate median spacing.
                // If there is an even number of distances, average the two middle values.
                // If there is an odd number of distances, use the middle value.
                if (centroidDists.length % 2 == 0) {
                    medianCentroidInterMitoUm = (centroidDists[mid - 1] + centroidDists[mid]) / 2;
                    medianEdgeToEdgeUm = (edgeDists[mid - 1] + edgeDists[mid]) / 2;
                } else {
                    medianCentroidInterMitoUm = centroidDists[mid];
                    medianEdgeToEdgeUm = edgeDists[mid];
                }
            }
			 // Calculate mitochondrial density normalised to neurite length
            mitoDensityPer100Um = mitoCount / neuriteLengthUm * 100;
			// Compile one summary row for the current neurite
            row = file + "," +
                  sliceNum + "," +
                  neuriteID + "," +
                  neuriteLengthUm + "," +
                  neuriteWidthUm + "," +
                  mitoCount + "," +
                  meanCentroidInterMitoUm + "," +
                  medianCentroidInterMitoUm + "," +
                  meanEdgeToEdgeUm + "," +
                  medianEdgeToEdgeUm + "," +
                  mitoDensityPer100Um + "," +
                  coverageIndex + "\n";
			// Append the neurite-level summary row to the output CSV
            File.append(row, summaryPath);

            // QC overlay
            // Duplicate the straightened mitochondrial image for visual quality control
            selectImage(straightID);
            run("Duplicate...", "title=Spacing_QC");
            qcID = getImageID();
			
			 // Convert to RGB so coloured spacing annotations can be drawn
            run("RGB Color");
            run("Line Width...", "line=1");
			
			// Display detected mitochondrial ROIs on the QC image
            roiManager("Show All without labels");

            // Green = edge-to-edge gap
            setColor("green");

            if (mitoCount > 1) {
                for (d = 1; d < mitoCount; d++) {
                    makeLine(xRightPx[d - 1], sh / 2 + 2, xLeftPx[d], sh / 2 + 2);
                    run("Draw");
                }
            }

            run("Flatten");

            saveAs("Tiff",
                overlayDir + file +
                "_slice" + sliceNum +
                "_neurite" + neuriteID +
                "_spacing_overlay.tif"
            );

            close();

            if (isOpen("Spacing_QC")) {
                close("Spacing_QC");
            }

            selectImage(maskID);
            close();

            selectImage(straightID);
            close();

            if (isOpen("Results")) {
                close("Results");
            }
        }

        close("Membrane_slice_" + sliceNum);
        close("Mito_slice_" + sliceNum);
    }

    closeAllOpenImages();
    if (isOpen("Exception")) {
	    selectWindow("Exception");
	    close("Exception");
	}
}


// -------------------------
// Coverage index helper
// -------------------------
// Calculates the fraction of the straightened neurite length
// that contains mitochondrial signal.
// Each x-column is counted as covered if it contains at least
// one non-zero pixel in the binary mitochondrial mask.
function getCoverageIndex(width, height) {
    coveredColumns = 0;
     // Scan each column along the straightened neurite length
    for (x = 0; x < width; x++) {
		// Track whether the current column contains any mitochondrial pixels
        columnHasMito = false;
		 // Scan down the height of the current column
        for (y = 0; y < height; y++) {

            v = getPixel(x, y);
			// In a binary mask, non-zero pixels represent mitochondrial signal
            if (v > 0) {
                columnHasMito = true;
                break;
            }
        }
		 // Count this column as covered if mitochondrial signal was detected
        if (columnHasMito == true) {
            coveredColumns++;
        }
    }
// Return the proportion of neurite length occupied by mitochondria
    return coveredColumns / width;
}


// -------------------------
// Close all images helper
// -------------------------
function closeAllOpenImages() {

    while (nImages > 0) {
        selectImage(nImages);
        close();
    }
}

exit("Done");