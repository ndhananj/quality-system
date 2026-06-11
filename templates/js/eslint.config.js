import sonarjs from "eslint-plugin-sonarjs";
import security from "eslint-plugin-security";
export default [{
  plugins: { sonarjs, security },
  rules: {
    "sonarjs/cognitive-complexity": ["error", 15],
    ...security.configs.recommended.rules,
  },
}];
