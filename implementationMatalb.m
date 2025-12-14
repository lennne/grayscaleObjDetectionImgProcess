% run_vibe_example.m this is only the vibe implementation without the
% kalman tracking
clc; clear;

% --- Step 1: Read video
video_path = 'samplevideo.mp4';
video_obj = VideoReader(video_path);

% Optional: Resize to speed up processing
resize_factor = 0.5;

% Read the first frame and preprocess
first_rgb_frame = readFrame(video_obj);
first_gray_frame = rgb2gray(imresize(first_rgb_frame, resize_factor));

% --- Step 2: Initialize ViBe
vibe_instance = ViBe_Class();  % Use default parameters
vibe_instance = vibe_instance.initialize(first_gray_frame);

% --- Step 3: Setup for output videos
binary_output = VideoWriter('vibeonlysegmentation_binary.avi');
color_output = VideoWriter('vibeonlysegmentation_colored.avi');
bbox_binary_output = VideoWriter('vibeonlysegmentation_bbox_binary.avi');
bbox_color_output = VideoWriter('vibeonlysegmentation_bbox_colored.avi');

fps = video_obj.FrameRate;
[binary_output.FrameRate, color_output.FrameRate, bbox_binary_output.FrameRate, bbox_color_output.FrameRate] = deal(fps);

open(binary_output);
open(color_output);
open(bbox_binary_output);
open(bbox_color_output);

% --- Step 4: Process remaining frames
frame_idx = 1;
segmentation_results = {};

while hasFrame(video_obj)
    % Read and preprocess next frame
    rgb_frame = readFrame(video_obj);
    gray_frame = rgb2gray(imresize(rgb_frame, resize_factor));

    % Apply ViBe foreground detection
    seg_map = vibe_instance.process_frame(gray_frame);
    segmentation_results{frame_idx} = seg_map;

    % --- Post-processing (morphology + blob detection)
    clean_mask = imopen(seg_map, strel('disk', 2));
    clean_mask = imclose(clean_mask, strel('disk', 5));

    stats = regionprops(clean_mask, 'BoundingBox', 'Area');
    stats = stats([stats.Area] > 100);  % Filter small blobs

    % --- Draw bounding boxes on binary image
    binary_with_bbox = repmat(clean_mask, 1, 1, 3);
    for i = 1:length(stats)
        binary_with_bbox = insertShape(binary_with_bbox, 'Rectangle', stats(i).BoundingBox, 'Color', 'red');
    end

    % --- Draw bounding boxes on color image
    color_with_bbox = imresize(rgb_frame, resize_factor);
    for i = 1:length(stats)
        color_with_bbox = insertShape(color_with_bbox, 'Rectangle', stats(i).BoundingBox, 'Color', 'green', 'LineWidth', 2);
    end

    % --- Save result to output videos
    writeVideo(binary_output, repmat(seg_map, 1, 1, 3)); % Raw binary
    writeVideo(color_output, imresize(rgb_frame, resize_factor)); % Raw color
    writeVideo(bbox_binary_output, binary_with_bbox); % Binary with bounding boxes
    writeVideo(bbox_color_output, color_with_bbox);   % Color with bounding boxes

    % Optional display
    imshowpair(color_with_bbox, binary_with_bbox, 'montage');
    title(['Bounding Boxes - Frame ', num2str(frame_idx)]);
    drawnow;

    frame_idx = frame_idx + 1;
end

% --- Step 5: Finalize
close(binary_output);
close(color_output);
close(bbox_binary_output);
close(bbox_color_output);
disp('All videos saved:');
disp(' - segmentation_binary.avi');
disp(' - segmentation_colored.avi');
disp(' - segmentation_bbox_binary.avi');
disp(' - segmentation_bbox_colored.avi');
