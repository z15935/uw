function x = validate_wave(x,fs)
%VALIDATE_WAVE Waveform contract: real, finite, mono N-by-1; no normalization.
validateattributes(fs,{'numeric'},{'scalar','real','finite','integer','>=',1000,'<=',384000});
validateattributes(x,{'numeric'},{'vector','real','finite','nonempty'});
x = double(x(:));
end
