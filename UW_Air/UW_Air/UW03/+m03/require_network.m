function require_network(c)
assert(isfield(c,'poolMode') && isequal(c.poolMode,false), ...
    'm03:PoolNetworkDisabled','Pool mode disables UDP. Select laboratory mode explicitly.');
end
