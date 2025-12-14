% ---- ViBe Background Subtractor ----
classdef ViBe < handle
    properties
        N = 20;
        R = 20;
        phi = 2;
        samples
        height
        width
        foreground
    end
    methods
        function obj = ViBe(frame)
            obj.height = size(frame, 1);
            obj.width = size(frame, 2);
            obj.samples = repmat(frame, 1, 1, obj.N);
            obj.foreground = zeros(obj.height, obj.width, 'uint8');
        end

        function fg = update(obj, frame)
            fg = zeros(obj.height, obj.width, 'uint8');
            for y = 2:obj.height-1
                for x = 2:obj.width-1
                    pixel = frame(y,x);
                    count = 0;
                    for n = 1:obj.N
                        if abs(double(pixel) - double(obj.samples(y,x,n))) < obj.R
                            count = count + 1;
                        end
                    end
                    if count < obj.phi
                        fg(y,x) = 255;
                    end
                    if rand < 0.01
                        obj.samples(y,x,randi(obj.N)) = pixel;
                    end
                    if rand < 0.01
                        dx = randi([-1,1]);
                        dy = randi([-1,1]);
                        obj.samples(y+dy,x+dx,randi(obj.N)) = pixel;
                    end
                end
            end
            obj.foreground = fg;
        end
    end
end