clc; clear; close all;%this is the vibe algorithm together with kalman tracking

videoPath = 'samplevideo.mp4';  % video file
outputPath = 'output_trackedIMG_vibeandkalman.avi';

% Read input video
vid = VideoReader(videoPath);
fps = vid.FrameRate;
width = vid.Width;
height = vid.Height;

% Video writer
writer = VideoWriter(outputPath);
writer.FrameRate = fps;
open(writer);

% Read first frame and initialize ViBe
firstFrame = readFrame(vid);
grayFirst = rgb2gray(firstFrame);

% Initialize ViBe background subtractor
vibe = ViBe_Class();
vibe = vibe.initialize(grayFirst);

% Initialize Kalman Background Model
kalmanBg = KalmanBackground(grayFirst);

% Initialize trackers struct array
trackers = struct('kf', {}, 'bbox', {}, 'id', {}, 'misses', {});
idCounter = 1;

% Create output directory for saving frames with bounding boxes
outputFrameDir = 'debug_vibeandkalman';
if ~exist(outputFrameDir, 'dir')
    mkdir(outputFrameDir);
end

figure;

frameNum = 0;

while hasFrame(vid)
    frame = readFrame(vid);
    frameNum = frameNum + 1;
    gray = rgb2gray(frame);
    
    % ViBe foreground mask
    fgMask = vibe.process_frame(gray);
    
    % Kalman Background foreground mask
    kalmanFgMask = kalmanBg.update(gray);
    
    % Combine masks (optional, here just use ViBe)
    combinedFgMask = fgMask;  % Or combine fgMask & kalmanFgMask
    
    % Morphological filtering
    combinedFgMask = imopen(combinedFgMask, strel('disk', 3));
    combinedFgMask = imclose(combinedFgMask, strel('disk', 5));
    
    % Find connected components and bounding boxes
    stats = regionprops(combinedFgMask, 'BoundingBox', 'Centroid', 'Area');
    
    % Filter blobs by area
    validIdx = find([stats.Area] > 150);
    boxes = vertcat(stats(validIdx).BoundingBox);
    centroids = vertcat(stats(validIdx).Centroid);
    
    % Update trackers using Kalman Filter and matching
    used = false(size(centroids,1),1);
    updatedTrackers = struct('kf', {}, 'bbox', {}, 'id', {}, 'misses', {});
    
    for i = 1:length(trackers)
        % Predict next position
        pred = predict(trackers(i).kf);
        matched = false;
        
        for j = 1:size(centroids,1)
            if used(j), continue; end
            dist = norm(pred - centroids(j,:)');
            if dist < 50
                % Correct with measurement
                correct(trackers(i).kf, centroids(j,:)');
                updatedTrackers(end+1).kf = trackers(i).kf; %#ok<SAGROW>
                updatedTrackers(end).bbox = boxes(j,:);
                updatedTrackers(end).id = trackers(i).id;
                updatedTrackers(end).misses = 0;
                used(j) = true;
                matched = true;
                break;
            end
        end
        
        if ~matched
            trackers(i).misses = trackers(i).misses + 1;
            if trackers(i).misses < 5
                updatedTrackers(end+1) = trackers(i); %#ok<SAGROW>
            end
        end
    end
    
    % Add new trackers for unmatched detections
    for j = 1:size(centroids,1)
        if ~used(j)
            kf = configureKalmanFilter('ConstantVelocity', centroids(j,:), [1,1], [1,1], 1);
            updatedTrackers(end+1).kf = kf; %#ok<SAGROW>
            updatedTrackers(end).bbox = boxes(j,:);
            updatedTrackers(end).id = idCounter;
            updatedTrackers(end).misses = 0;
            idCounter = idCounter + 1;
        end
    end
    
    trackers = updatedTrackers;
    
    % Draw bounding boxes and IDs on the frame
    outputFrame = frame;
    for i = 1:length(trackers)
        box = trackers(i).bbox;
        outputFrame = insertShape(outputFrame, 'Rectangle', box, 'Color', 'green', 'LineWidth', 2);
        outputFrame = insertText(outputFrame, [box(1), box(2)-15], ...
            sprintf('ID: %d', trackers(i).id), 'BoxColor', 'yellow', 'FontSize', 10);
    end
    
    imshow(outputFrame);
    title('Tracked Objects');
    drawnow;
    
    % Save frame with bounding boxes and IDs to debug_vibeandkalman folder
    imwrite(outputFrame, fullfile(outputFrameDir, sprintf('frame_%04d.png', frameNum)));
    
    writeVideo(writer, outputFrame);
end

close(writer);
disp('Done. Output saved.');
