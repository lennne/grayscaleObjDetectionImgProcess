% MATLAB Version of Kalman Tracker and Background Subtraction

% ---- Kalman Tracker Class ----
classdef KalmanTracker < handle
    properties
        kf
        id
        misses = 0
        bbox
    end
    methods
        function obj = KalmanTracker(bbox)
            obj.kf = configureKalmanFilter('ConstantVelocity', bbox(1:2), [1, 1], [1, 1], 1);
            obj.id = randi(1000);
            obj.bbox = bbox;
        end

        function pred = predict(obj)
            pred = predict(obj.kf);
        end

        function update(obj, bbox)
            correct(obj.kf, bbox(1:2));
            obj.bbox = bbox;
            obj.misses = 0;
        end

        function bbox = getState(obj)
            state = obj.kf.State;
            bbox = [state(1:2)' obj.bbox(3:4)];
        end
    end
end