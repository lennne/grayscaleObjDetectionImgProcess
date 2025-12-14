% ---- Kalman Background Model ----
classdef KalmanBackground < handle
    properties
        bg
        P
        Q
        R
        height
        width
    end
    methods
        function obj = KalmanBackground(frame, q, r)
            if nargin < 2, q = 0.001; end
            if nargin < 3, r = 0.1; end
            obj.height = size(frame,1);
            obj.width = size(frame,2);
            obj.bg = double(frame);
            obj.P = ones(obj.height, obj.width) * 100;
            obj.Q = q;
            obj.R = r;
        end

        function fg = update(obj, frame)
            frame = double(frame);
            P_pred = obj.P + obj.Q;
            K = P_pred ./ (P_pred + obj.R);
            obj.bg = obj.bg + K .* (frame - obj.bg);
            obj.P = (1 - K) .* P_pred;
            fg = uint8(abs(frame - obj.bg) > 20) * 255;
        end
    end
end
