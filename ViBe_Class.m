% ViBe_Class.m
classdef ViBe_Class
    properties
        N          % Number of samples per pixel [5, 11]
        R          % Radius of the sphere for comparison [5, 13]
        min_matches % Minimum matches for background classification [5, 13]
        phi        % Subsampling factor [5, 30]
        
        background_samples % Stores N samples for each pixel (height, width, N) [6, 11]
        height
        width
    end
    
    methods
        function obj = ViBe_Class(num_samples, radius, min_matches, subsampling_factor)
            % Constructor for ViBe background subtraction model.
            % Parameters are based on the ViBe algorithm described in [4] and its pseudo-code [5].
            if nargin < 4 % Set default values if not provided
                obj.N = 20; % Default value [5]
                obj.R = 20; % Default value [5]
                obj.min_matches = 2; % Default value [5]
                obj.phi = 16; % Default value [5]
            else
                obj.N = num_samples;
                obj.R = radius;
                obj.min_matches = min_matches;
                obj.phi = subsampling_factor;
            end
        end
        
        function obj = initialize(obj, first_frame)
            % Initializes the background model from a single frame [14, 15].
            % Pixel models are populated with values from their spatial neighborhood [16, 17].
            % Args:
            %   first_frame (uint8 np.ndarray): The first grayscale image frame (height, width).
            
            [obj.height, obj.width] = size(first_frame);
            obj.background_samples = zeros(obj.height, obj.width, obj.N, 'uint8');
            
            % Iterate over each pixel to initialize its N samples [16, 17]
            for y = 1:obj.height
                for x = 1:obj.width
                    for i = 1:obj.N
                        % Randomly pick a neighbor's pixel value for initialization [16, 17]
                        % Uses an 8-connected neighborhood [16]. Boundary conditions are handled.
                        while true
                            % Define neighborhood bounds (Matlab is 1-indexed)
                            min_ny = max(1, y - 1);
                            max_ny = min(obj.height, y + 1);
                            min_nx = max(1, x - 1);
                            max_nx = min(obj.width, x + 1);
                            
                            ny = randi([min_ny, max_ny]);
                            nx = randi([min_nx, max_nx]);
                            
                            % Ensure it's a neighbor and not the pixel itself, unless it's a 1x1 image (edge case)
                            if (ny ~= y || nx ~= x) || (obj.height == 1 && obj.width == 1)
                                break;
                            end
                        end
                        obj.background_samples(y, x, i) = first_frame(ny, nx);
                    end
                end
            end
        end
        
        function segmentation_map = process_frame(obj, current_frame)
            % Processes a new frame to segment foreground from background and updates the model.
            % Follows the steps described in the ViBe pseudo-code [6-9].
            % Args:
            %   current_frame (uint8 np.ndarray): The current grayscale image frame (height, width).
            % Returns:
            %   segmentation_map (uint8 np.ndarray): A binary segmentation map (255 for foreground, 0 for background).
            
            if isempty(obj.background_samples) || any(size(current_frame) ~= [obj.height, obj.width])
                error('ViBe:ModelNotInitialized', 'ViBe model not initialized or frame size mismatch. Call initialize() first.');
            end
            
            segmentation_map = zeros(obj.height, obj.width, 'uint8');
            
            % Define background and foreground identifiers [6]
            background_val = uint8(0);
            foreground_val = uint8(255);
            
            % Iterate over each pixel [6]
            for y = 1:obj.height
                for x = 1:obj.width
                    pixel_value = current_frame(y, x);
                    
                    % 1. Compare pixel to background model [6]
                    count = 0;
                    for i = 1:obj.N
                        % Euclidean distance for grayscale is absolute difference [7]
                        % Use int16 for subtraction to prevent overflow with uint8
                        dist = abs(int16(pixel_value) - int16(obj.background_samples(y, x, i))); 
                        if dist < obj.R
                            count = count + 1;
                        end
                        % Optimization: stop early if #min matches are found [7, 13]
                        if count >= obj.min_matches
                            break;
                        end
                    end
                    
                    % 2. Classify pixel and update model [7]
                    if count >= obj.min_matches
                        % Classified as background [7]
                        segmentation_map(y, x) = background_val;
                        
                        % 3. Update current pixel model (random subsampling, memoryless policy) [7, 18, 21]
                        if randi([0, obj.phi - 1]) == 0 % Check if this pixel should be updated
                            % Replace a randomly chosen sample in the current pixel's model [8, 18]
                            sample_idx_to_replace = randi([1, obj.N]); % Matlab randi is inclusive
                            obj.background_samples(y, x, sample_idx_to_replace) = pixel_value;
                        end
                        
                        % 4. Update neighboring pixel model (spatial propagation) [8, 22, 23]
                        if randi([0, obj.phi - 1]) == 0 % Check if a neighbor should be updated
                            % Choose a neighboring pixel randomly [8, 23]. Uses 8-connected neighborhood [16].
                            while true
                                dy = randi([-1, 1]);
                                dx = randi([-1, 1]);
                                nx = x + dx;
                                ny = y + dy;
                                
                                % Ensure the chosen neighbor is within bounds (1-indexed) and not the current pixel itself
                                if (nx >= 1 && nx <= obj.width && ny >= 1 && ny <= obj.height && ...
                                    (nx ~= x || ny ~= y))
                                    break;
                                elseif obj.height == 1 && obj.width == 1 % Special case for 1x1 image (no distinct neighbors)
                                    nx = x; ny = y; 
                                    break;
                                end
                            end
                            % Replace a randomly chosen sample in the neighbor's model [9, 23]
                            sample_idx_to_replace = randi([1, obj.N]);
                            obj.background_samples(ny, nx, sample_idx_to_replace) = pixel_value;
                        end
                    else
                        % Classified as foreground [9]
                        segmentation_map(y, x) = foreground_val;
                    end
                end
            end
        end
    end
end
