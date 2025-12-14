clc; clear;

% --- Input/output paths
videoPath = 'IMG_0430.mp4'; % Set your actual video path
outputPath = 'output_tracked_mog_IMG_0430.avi';

% --- Read input video
vid = VideoReader(videoPath);
fps = vid.FrameRate;
width = vid.Width;
height = vid.Height;

% --- Video writer
writer = VideoWriter(outputPath);
writer.FrameRate = fps;
open(writer);

% --- Initialize Mixture of Gaussians foreground detector
foregroundDetector = vision.ForegroundDetector('NumGaussians', 3, ...
                                              'NumTrainingFrames', 50, ...
                                              'MinimumBackgroundRatio', 0.7);

% --- Kalman tracker initialization
trackers = struct('kf', {}, 'bbox', {}, 'id', {}, 'misses', {});
idCounter = 1;

% --- Create folder to save debug images
debugFolder = 'debug_mog';
if ~exist(debugFolder, 'dir')
    mkdir(debugFolder);
end

while hasFrame(vid)
    frame = readFrame(vid);
    gray = rgb2gray(frame);

    % --- MoG foreground mask
    rawFgMask = step(foregroundDetector, gray);

    % --- Save grayscale and raw mask
    frameNumber = round(vid.CurrentTime * fps);
    imwrite(gray, fullfile(debugFolder, sprintf('frame_%04d_gray.png', frameNumber)));
    imwrite(rawFgMask, fullfile(debugFolder, sprintf('frame_%04d_rawmask.png', frameNumber)));

    % --- Morphological preprocessing
    fgMask = imopen(rawFgMask, strel('disk', 3));
    fgMask = imclose(fgMask, strel('disk', 5));

    % --- Save morphologically processed mask
    imwrite(fgMask, fullfile(debugFolder, sprintf('frame_%04d_morphmask.png', frameNumber)));

    % --- Find blobs
    stats = regionprops(fgMask, 'BoundingBox', 'Centroid', 'Area');
    boxes = cat(1, stats([stats.Area] > 150).BoundingBox);
    centroids = cat(1, stats([stats.Area] > 150).Centroid);

    % --- Track matching and Kalman prediction
    updatedTrackers = struct('kf', {}, 'bbox', {}, 'id', {}, 'misses', {});
    used = false(size(centroids, 1), 1);

    for i = 1:length(trackers)
        pred = predict(trackers(i).kf);
        matched = false;

        for j = 1:size(centroids, 1)
            if used(j), continue; end
            d = norm(pred - centroids(j,:)');
            if d < 50
                correct(trackers(i).kf, centroids(j,:)');
                updatedTrackers(end+1).kf = trackers(i).kf;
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
                updatedTrackers(end+1) = trackers(i);
            end
        end
    end

    % --- Add new tracks
    for j = 1:size(centroids, 1)
        if ~used(j)
            kf = configureKalmanFilter('ConstantVelocity', centroids(j,:), [1, 1], [1, 1], 1);
            updatedTrackers(end+1).kf = kf;
            updatedTrackers(end).bbox = boxes(j,:);
            updatedTrackers(end).id = idCounter;
            updatedTrackers(end).misses = 0;
            idCounter = idCounter + 1;
        end
    end

    trackers = updatedTrackers;

    % --- Draw bounding boxes
    outputFrame = frame;
    for i = 1:length(trackers)
        box = trackers(i).bbox;
        outputFrame = insertShape(outputFrame, 'Rectangle', box, 'Color', 'green', 'LineWidth', 2);
        outputFrame = insertText(outputFrame, [box(1), box(2)-15], ...
            sprintf('ID: %d', trackers(i).id), 'BoxColor', 'yellow', 'FontSize', 10);
    end

    % --- Display and write output
    drawnow;
    writeVideo(writer, outputFrame);
end

close(writer);
disp('Done. Output saved.');
