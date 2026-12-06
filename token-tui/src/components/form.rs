use std::collections::HashMap;
use crate::components::input::Input;

pub struct Form {
    pub inputs: HashMap<String, Input>,
    pub focused_index: usize,
}

impl Form {
    pub fn new() -> Self {
        Self {
            inputs: HashMap::new(),
            focused_index: 0,
        }
    }
    
    pub fn add_input(&mut self, name: &str, input: Input) {
        self.inputs.insert(name.to_string(), input);
    }
    
    pub fn get_value(&self, name: &str) -> Option<&str> {
        self.inputs.get(name).map(|i| i.get_value())
    }
}

impl Default for Form {
    fn default() -> Self {
        Self::new()
    }
}
